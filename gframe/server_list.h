#ifndef SERVER_LIST_H
#define SERVER_LIST_H

#include <memory>
#include <mutex>
#include <string>
#include <vector>

namespace ygo {

// Default port of ygopro_server / YGOPro hosts.
constexpr int SERVER_LIST_DEFAULT_PORT = 7911;
constexpr size_t SERVER_LIST_MAX_SERVERS = 200;
constexpr size_t SERVER_LIST_MAX_BYTES = 256 * 1024;
// Last list that was downloaded, so the servers are still there offline and after a restart.
constexpr const char* SERVER_LIST_CACHE_FILE = "serverlist.txt";

struct ServerEntry {
	std::wstring name;
	std::wstring host;
	int port{ SERVER_LIST_DEFAULT_PORT };
};

/*
 * Server list text, UTF-8, one server per line:
 *   My server|example.com|7911
 *   example.com:7911 My server
 *   example.com 7911 My server
 *   example.com                  (port 7911)
 * Empty lines and lines starting with # or ; are skipped, and so are lines without a valid host or port.
 */
std::vector<ServerEntry> ParseServerList(const std::string& text);

// Blocking HTTP GET. http:// works everywhere; https:// needs Windows (WinINet).
// On failure returns false and a short English reason in *error.
bool HttpGet(const std::string& url, std::string* body, std::string* error);

// One download running in its own thread; the main loop picks up the result when done is set.
struct ServerListDownload {
	std::mutex mtx;
	bool done{ false };
	bool ok{ false };
	std::string body;
	std::string error;
};
void RunServerListDownload(std::string url, std::shared_ptr<ServerListDownload> job);

}

#endif // SERVER_LIST_H
