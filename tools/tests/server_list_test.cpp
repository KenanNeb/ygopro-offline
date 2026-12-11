// Tests for the server list parser (no window or network needed).
// Build and run from the repo root:
//   g++ -std=c++14 -I gframe -o /tmp/server_list_test tools/tests/server_list_test.cpp gframe/server_list.cpp && /tmp/server_list_test
#include <clocale>
#include <cstdio>
#include <string>
#include "server_list.h"

static int failures = 0;
#define CHECK(cond) do { if(!(cond)) { std::printf("FAIL line %d: %s\n", __LINE__, #cond); ++failures; } } while(0)

namespace ygo {
// stand-in for the real download in http_get.cpp
bool HttpGet(const std::string& url, std::string* body, std::string* error) {
	if(url == "http://example.com/list.txt") {
		*body = "A|1.2.3.4|7911\n";
		return true;
	}
	*error = "could not connect to nowhere";
	return false;
}
}

int main() {
	using namespace ygo;
	if(!std::setlocale(LC_ALL, "C.UTF-8"))
		std::setlocale(LC_ALL, "en_US.UTF-8");

	const char* text =
		"\xEF\xBB\xBF# my servers\n"
		"My server|example.com|7911\r\n"
		"\n"
		"; another comment\n"
		"Second | 10.0.0.2 | 8000 \n"
		"Third|play.example.org:7922\n"
		"Fourth|host4\n"
		"example.net:7000 Net server\n"
		"192.168.1.5 7912 LAN box\n"
		"lonely.host\n"
		"bad|host with space|7911\n"
		"bad port|host5|99999\n"
		"bad port 2|host6|abc\n"
		"host7:0\n"
		"|  |7911\n"
		"Az\xC9\x99rbaycan|az.example.com|7911\n";
	std::vector<ServerEntry> list = ParseServerList(text);
	CHECK(list.size() == 8);
	if(list.size() == 8) {
		CHECK(list[0].name == L"My server" && list[0].host == L"example.com" && list[0].port == 7911);
		CHECK(list[1].name == L"Second" && list[1].host == L"10.0.0.2" && list[1].port == 8000);
		CHECK(list[2].name == L"Third" && list[2].host == L"play.example.org" && list[2].port == 7922);
		CHECK(list[3].name == L"Fourth" && list[3].host == L"host4" && list[3].port == SERVER_LIST_DEFAULT_PORT);
		CHECK(list[4].name == L"Net server" && list[4].host == L"example.net" && list[4].port == 7000);
		CHECK(list[5].name == L"LAN box" && list[5].host == L"192.168.1.5" && list[5].port == 7912);
		CHECK(list[6].name == L"lonely.host:7911" && list[6].host == L"lonely.host" && list[6].port == 7911);
		CHECK(list[7].name == L"Azərbaycan" && list[7].host == L"az.example.com");
	}
	CHECK(ParseServerList("").empty());
	CHECK(ParseServerList("<html><body>Not found</body></html>").empty());
	// no newline at the end
	CHECK(ParseServerList("x|1.1.1.1|1").size() == 1);
	// the list is capped
	std::string many;
	for(int i = 0; i < 500; ++i)
		many += "s|host" + std::to_string(i) + "|7911\n";
	CHECK(ParseServerList(many).size() == SERVER_LIST_MAX_SERVERS);

	auto job = std::make_shared<ServerListDownload>();
	RunServerListDownload("http://example.com/list.txt", job);
	CHECK(job->done && job->ok && job->body == "A|1.2.3.4|7911\n" && job->error.empty());
	auto bad = std::make_shared<ServerListDownload>();
	RunServerListDownload("http://nowhere/", bad);
	CHECK(bad->done && !bad->ok && !bad->error.empty());

	if(failures == 0)
		std::printf("server_list_test: all passed\n");
	return failures ? 1 : 0;
}
