// HTTP download for the server list: WinINet on Windows (http and https), libevent elsewhere (http only).
#include "server_list.h"
#include "bufferio.h"
#ifdef _WIN32
#include <windows.h>
#include <wininet.h>
#else
#include <event2/buffer.h>
#include <event2/dns.h>
#include <event2/event.h>
#include <event2/http.h>
#include <event2/keyvalq_struct.h>
#endif

namespace ygo {

#ifdef _WIN32

bool HttpGet(const std::string& url, std::string* body, std::string* error) {
	body->clear();
	std::wstring wurl = BufferIO::DecodeUTF8String(url);
	if(wurl.compare(0, 7, L"http://") != 0 && wurl.compare(0, 8, L"https://") != 0) {
		*error = "the address must start with http:// or https://";
		return false;
	}
	HINTERNET net = InternetOpenW(L"YGOPro", INTERNET_OPEN_TYPE_PRECONFIG, nullptr, nullptr, 0);
	if(!net) {
		*error = "no internet access (" + std::to_string(GetLastError()) + ")";
		return false;
	}
	DWORD timeout = 10000;
	InternetSetOptionW(net, INTERNET_OPTION_CONNECT_TIMEOUT, &timeout, sizeof timeout);
	InternetSetOptionW(net, INTERNET_OPTION_RECEIVE_TIMEOUT, &timeout, sizeof timeout);
	InternetSetOptionW(net, INTERNET_OPTION_SEND_TIMEOUT, &timeout, sizeof timeout);
	DWORD flags = INTERNET_FLAG_RELOAD | INTERNET_FLAG_NO_CACHE_WRITE | INTERNET_FLAG_NO_COOKIES | INTERNET_FLAG_NO_UI;
	HINTERNET req = InternetOpenUrlW(net, wurl.c_str(), nullptr, 0, flags, 0);
	if(!req) {
		*error = "could not connect (" + std::to_string(GetLastError()) + ")";
		InternetCloseHandle(net);
		return false;
	}
	bool ok = true;
	DWORD status = 0;
	DWORD len = sizeof status;
	if(HttpQueryInfoW(req, HTTP_QUERY_STATUS_CODE | HTTP_QUERY_FLAG_NUMBER, &status, &len, nullptr) && status != 200) {
		*error = "the server answered HTTP " + std::to_string(status);
		ok = false;
	}
	char buf[4096];
	DWORD read = 0;
	while(ok) {
		if(!InternetReadFile(req, buf, sizeof buf, &read)) {
			*error = "download broke off (" + std::to_string(GetLastError()) + ")";
			ok = false;
			break;
		}
		if(read == 0)
			break;
		body->append(buf, read);
		if(body->size() > SERVER_LIST_MAX_BYTES) {
			*error = "the list is too big";
			ok = false;
		}
	}
	InternetCloseHandle(req);
	InternetCloseHandle(net);
	return ok;
}

#else

namespace {
struct HttpResult {
	event_base* base{};
	std::string* body{};
	int status{ 0 };
	std::string location;
};
void OnHttpDone(evhttp_request* req, void* arg) {
	auto* res = static_cast<HttpResult*>(arg);
	if(req) {
		res->status = evhttp_request_get_response_code(req);
		evbuffer* input = evhttp_request_get_input_buffer(req);
		size_t n = evbuffer_get_length(input);
		if(n > SERVER_LIST_MAX_BYTES + 1)
			n = SERVER_LIST_MAX_BYTES + 1;
		res->body->resize(n);
		if(n)
			evbuffer_copyout(input, &(*res->body)[0], n);
		const char* loc = evhttp_find_header(evhttp_request_get_input_headers(req), "Location");
		if(loc)
			res->location = loc;
	}
	event_base_loopexit(res->base, nullptr);
}
// one request, no redirect handling; status 0 means no answer
bool HttpGetOnce(const std::string& url, std::string* body, int* status, std::string* location, std::string* error) {
	evhttp_uri* uri = evhttp_uri_parse(url.c_str());
	if(!uri || !evhttp_uri_get_host(uri) || !evhttp_uri_get_scheme(uri)) {
		if(uri)
			evhttp_uri_free(uri);
		*error = "the address is not valid";
		return false;
	}
	std::string scheme = evhttp_uri_get_scheme(uri);
	if(scheme != "http") {
		evhttp_uri_free(uri);
		*error = scheme == "https" ? "https:// works only on Windows here, use http://" : "the address must start with http://";
		return false;
	}
	std::string host = evhttp_uri_get_host(uri);
	int port = evhttp_uri_get_port(uri);
	if(port < 0)
		port = 80;
	std::string path = evhttp_uri_get_path(uri) ? evhttp_uri_get_path(uri) : "";
	if(path.empty())
		path = "/";
	if(evhttp_uri_get_query(uri)) {
		path += "?";
		path += evhttp_uri_get_query(uri);
	}
	evhttp_uri_free(uri);
	event_base* base = event_base_new();
	evdns_base* dns = base ? evdns_base_new(base, EVDNS_BASE_INITIALIZE_NAMESERVERS) : nullptr;
	evhttp_connection* conn = dns ? evhttp_connection_base_new(base, dns, host.c_str(), (unsigned short)port) : nullptr;
	HttpResult res;
	res.base = base;
	res.body = body;
	bool ok = false;
	if(conn) {
		evhttp_connection_set_timeout(conn, 10);
		evhttp_request* req = evhttp_request_new(OnHttpDone, &res);
		evkeyvalq* headers = evhttp_request_get_output_headers(req);
		std::string host_header = host;
		if(port != 80)
			host_header += ":" + std::to_string(port);
		evhttp_add_header(headers, "Host", host_header.c_str());
		evhttp_add_header(headers, "User-Agent", "YGOPro");
		evhttp_add_header(headers, "Connection", "close");
		if(evhttp_make_request(conn, req, EVHTTP_REQ_GET, path.c_str()) == 0) {
			event_base_dispatch(base);
			ok = true;
		} else {
			*error = "could not send the request";
		}
	} else {
		*error = "could not start the connection";
	}
	if(conn)
		evhttp_connection_free(conn);
	if(dns)
		evdns_base_free(dns, 0);
	if(base)
		event_base_free(base);
	*status = res.status;
	*location = res.location;
	if(ok && res.status == 0) {
		*error = "could not connect to " + host;
		ok = false;
	}
	return ok;
}
}

bool HttpGet(const std::string& url, std::string* body, std::string* error) {
	std::string current = url;
	for(int hop = 0; hop < 4; ++hop) {
		body->clear();
		int status = 0;
		std::string location;
		if(!HttpGetOnce(current, body, &status, &location, error))
			return false;
		if((status == 301 || status == 302 || status == 303 || status == 307 || status == 308) && !location.empty()) {
			if(location[0] == '/') {
				// same server, new path
				size_t slash = current.find('/', current.find("://") + 3);
				current = current.substr(0, slash) + location;
			} else {
				current = location;
			}
			continue;
		}
		if(status != 200) {
			*error = "the server answered HTTP " + std::to_string(status);
			return false;
		}
		if(body->size() > SERVER_LIST_MAX_BYTES) {
			*error = "the list is too big";
			return false;
		}
		return true;
	}
	*error = "too many redirects";
	return false;
}

#endif

}
