// Small command-line wrapper around ygo::HttpGet for tools/tests/test_http_get.py.
// Prints "OK <n>" and the body, or "ERR <reason>".
#include <clocale>
#include <cstdio>
#include <string>
#include "server_list.h"

int main(int argc, char** argv) {
	std::setlocale(LC_ALL, "C.UTF-8");
	if(argc != 2)
		return 2;
	std::string body, error;
	if(ygo::HttpGet(argv[1], &body, &error)) {
		std::printf("OK %d\n%s", (int)body.size(), body.c_str());
		std::vector<ygo::ServerEntry> list = ygo::ParseServerList(body);
		std::printf("\nSERVERS %d\n", (int)list.size());
		return 0;
	}
	std::printf("ERR %s\n", error.c_str());
	return 1;
}
