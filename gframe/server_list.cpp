#include "server_list.h"
#include "bufferio.h"
#include <cstdlib>
#include <cstring>

namespace ygo {

static std::string Trim(const std::string& s) {
	size_t b = 0, e = s.size();
	while(b < e && (s[b] == ' ' || s[b] == '\t' || s[b] == '\r' || s[b] == '\n'))
		++b;
	while(e > b && (s[e - 1] == ' ' || s[e - 1] == '\t' || s[e - 1] == '\r' || s[e - 1] == '\n'))
		--e;
	return s.substr(b, e - b);
}

// -1 when not a number in 1..65535
static int ParsePort(const std::string& s) {
	if(s.empty() || s.size() > 5)
		return -1;
	for(char c : s)
		if(c < '0' || c > '9')
			return -1;
	int port = std::atoi(s.c_str());
	return (port >= 1 && port <= 65535) ? port : -1;
}

static bool ValidHost(const std::string& host) {
	if(host.empty() || host.size() > 99)
		return false;
	// host names and IPv4 addresses only
	for(char c : host)
		if(!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '.' || c == '-' || c == '_'))
			return false;
	return true;
}

// "host:port" or "host"; *port keeps its value when no port is given
static bool SplitHostPort(const std::string& s, std::string* host, int* port) {
	size_t colon = s.rfind(':');
	if(colon != std::string::npos && s.find(':') == colon) {
		int p = ParsePort(s.substr(colon + 1));
		if(p < 0)
			return false;
		*host = s.substr(0, colon);
		*port = p;
	} else {
		*host = s;
	}
	return ValidHost(*host);
}

static void AddServer(std::vector<ServerEntry>* out, const std::string& name, const std::string& host, int port) {
	ServerEntry entry;
	entry.host = BufferIO::DecodeUTF8String(host);
	entry.port = port;
	entry.name = BufferIO::DecodeUTF8String(name);
	if(entry.name.empty())
		entry.name = entry.host + L":" + std::to_wstring(port);
	if(entry.name.size() > 60)
		entry.name.resize(60);
	out->push_back(entry);
}

std::vector<ServerEntry> ParseServerList(const std::string& text) {
	std::vector<ServerEntry> out;
	size_t pos = 0;
	if(text.compare(0, 3, "\xEF\xBB\xBF") == 0)
		pos = 3;
	while(pos < text.size() && out.size() < SERVER_LIST_MAX_SERVERS) {
		size_t end = text.find('\n', pos);
		if(end == std::string::npos)
			end = text.size();
		std::string line = Trim(text.substr(pos, end - pos));
		pos = end + 1;
		if(line.empty() || line[0] == '#' || line[0] == ';')
			continue;
		std::string name, host;
		int port = SERVER_LIST_DEFAULT_PORT;
		if(line.find('|') != std::string::npos) {
			// name|host|port
			size_t a = line.find('|');
			size_t b = line.find('|', a + 1);
			name = Trim(line.substr(0, a));
			std::string hostpart = Trim(line.substr(a + 1, b == std::string::npos ? std::string::npos : b - a - 1));
			if(!SplitHostPort(hostpart, &host, &port))
				continue;
			if(b != std::string::npos) {
				std::string portpart = Trim(line.substr(b + 1));
				if(!portpart.empty()) {
					int p = ParsePort(portpart);
					if(p < 0)
						continue;
					port = p;
				}
			}
		} else {
			// host[:port] [port] [name]
			size_t sp = line.find_first_of(" \t");
			std::string first = line.substr(0, sp);
			std::string rest = sp == std::string::npos ? std::string() : Trim(line.substr(sp));
			if(!SplitHostPort(first, &host, &port))
				continue;
			if(first.find(':') == std::string::npos && !rest.empty()) {
				size_t sp2 = rest.find_first_of(" \t");
				int p = ParsePort(rest.substr(0, sp2));
				if(p > 0) {
					port = p;
					rest = sp2 == std::string::npos ? std::string() : Trim(rest.substr(sp2));
				}
			}
			name = rest;
		}
		AddServer(&out, name, host, port);
	}
	return out;
}

void RunServerListDownload(std::string url, std::shared_ptr<ServerListDownload> job) {
	std::string body, error;
	bool ok = HttpGet(url, &body, &error);
	std::lock_guard<std::mutex> lock(job->mtx);
	job->ok = ok;
	job->body.swap(body);
	job->error = error;
	job->done = true;
}

}
