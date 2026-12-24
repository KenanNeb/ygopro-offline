// YGOPro headless dedicated server.
// Opens one room with the settings given on the command line; players join it with
// "Join Game" (IP + port). When the room closes, a new one is opened, until stopped.
//
//   ygopro_server [--port 7911] [--mode single|match|tag] [--cards all|ocg|tcg|both|custom|noexcl|rush]
//                 [--duel-rule 1-5] [--lflist N] [--lp 8000] [--hand 5 (rush: 4)] [--draw 1] [--time 180]
//                 [--name "Room"] [--password ""] [--no-check-deck] [--no-shuffle-deck] [--once]
//                 [--ai easy|medium|hard --ai-deck deck.ydk] [--seed N]
//
// With --ai the first player who joins duels the built-in computer opponent (single or match mode).
//
// Exit codes: 0 normal, 1 bad arguments or data, 2 port cannot be opened.

#include <atomic>
#include <chrono>
#include <csignal>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <sstream>
#include <string>
#include <thread>
#ifdef _WIN32
#include <winsock2.h>
#endif
#include <event2/thread.h>
#include "config.h"
#include "netserver.h"
#include "data_manager.h"
#include "deck_manager.h"
#include "server_game.h"
#include "duel_ai.h"
#include "file_system.h"
#include "../ocgcore/common.h"

namespace ygo {
Game* mainGame;
}

namespace {

std::atomic<bool> g_stop{ false };

void OnSignal(int) {
	g_stop = true;
}

void PrintUsage() {
	std::fprintf(stderr,
		"usage: ygopro_server [--port 7911] [--mode single|match|tag]\n"
		"                     [--cards all|ocg|tcg|both|custom|noexcl|rush] [--duel-rule 1-5]\n"
		"                     [--lflist N] [--lp 8000] [--hand 5] [--draw 1] [--time 180]\n"
		"                     [--name Room] [--password PASS] [--no-check-deck] [--no-shuffle-deck] [--once]\n"
		"                     [--ai easy|medium|hard --ai-deck deck.ydk] [--seed N (tests: same duels every time)]\n");
}

bool ParseInt(const char* s, long lo, long hi, long* out) {
	char* end = nullptr;
	long v = std::strtol(s, &end, 10);
	if (!s[0] || *end || v < lo || v > hi)
		return false;
	*out = v;
	return true;
}

void ToWide(const char* utf8, wchar_t* out, size_t count) {
	wchar_t buf[256]{};
	BufferIO::DecodeUTF8(utf8, buf);
	std::wcsncpy(out, buf, count - 1);
	out[count - 1] = 0;
}

}

int main(int argc, char* argv[]) {
#ifdef _WIN32
	WSADATA wsaData;
	WSAStartup(MAKEWORD(2, 2), &wsaData);
	evthread_use_windows_threads();
#else
	evthread_use_pthreads();
	std::signal(SIGPIPE, SIG_IGN);
#endif
	std::signal(SIGINT, OnSignal);
	std::signal(SIGTERM, OnSignal);

	long port = 7911, lflist_index = 0, lp = 8000, hand = -1, draw = 1, time_limit = 180, duel_rule = CURRENT_RULE;
	int cards = 5, mode = MODE_SINGLE;
	bool check_deck = true, shuffle_deck = true, once = false;
	wchar_t room_name[20] = L"Game";
	wchar_t password[20] = L"";
	int ai_level = -1;
	long seed = -1;
	std::string ai_deck_file;

	for (int i = 1; i < argc; ++i) {
		std::string a = argv[i];
		auto next = [&](long lo, long hi, long* out) {
			if (i + 1 >= argc || !ParseInt(argv[i + 1], lo, hi, out)) {
				std::fprintf(stderr, "invalid value for %s\n", a.c_str());
				std::exit(1);
			}
			++i;
		};
		auto next_str = [&]() -> const char* {
			if (i + 1 >= argc) {
				std::fprintf(stderr, "missing value for %s\n", a.c_str());
				std::exit(1);
			}
			return argv[++i];
		};
		if (a == "--port") next(1, 65535, &port);
		else if (a == "--lflist") next(0, 1000, &lflist_index);
		else if (a == "--lp") next(1, 999999, &lp);
		else if (a == "--hand") next(1, 40, &hand);
		else if (a == "--draw") next(1, 35, &draw);
		else if (a == "--time") next(0, 65535, &time_limit);
		else if (a == "--duel-rule") next(1, CURRENT_RULE, &duel_rule);
		else if (a == "--mode") {
			std::string m = next_str();
			if (m == "single") mode = MODE_SINGLE;
			else if (m == "match") mode = MODE_MATCH;
			else if (m == "tag") mode = MODE_TAG;
			else { std::fprintf(stderr, "unknown mode: %s\n", m.c_str()); return 1; }
		} else if (a == "--cards") {
			std::string c = next_str();
			const char* names[] = { "ocg", "tcg", "both", "custom", "noexcl", "all", "rush" };
			cards = -1;
			for (int k = 0; k < 7; ++k)
				if (c == names[k]) cards = k;
			if (cards < 0) { std::fprintf(stderr, "unknown card pool: %s\n", c.c_str()); return 1; }
		}
		else if (a == "--name") ToWide(next_str(), room_name, 20);
		else if (a == "--password") ToWide(next_str(), password, 20);
		else if (a == "--no-check-deck") check_deck = false;
		else if (a == "--no-shuffle-deck") shuffle_deck = false;
		else if (a == "--once") once = true;
		else if (a == "--ai") {
			std::string l = next_str();
			if (l == "easy") ai_level = ygo::AI_LEVEL_EASY;
			else if (l == "medium") ai_level = ygo::AI_LEVEL_MEDIUM;
			else if (l == "hard") ai_level = ygo::AI_LEVEL_HARD;
			else { std::fprintf(stderr, "unknown AI level: %s\n", l.c_str()); return 1; }
		}
		else if (a == "--ai-deck") ai_deck_file = next_str();
		else if (a == "--seed") next(0, 0x7fffffff, &seed);
		else if (a == "-h" || a == "--help") { PrintUsage(); return 0; }
		else { std::fprintf(stderr, "unknown option: %s\n", a.c_str()); PrintUsage(); return 1; }
	}

	ygo::Game game;
	ygo::mainGame = &game;
	ygo::deckManager.LoadLFList();
	if (!ygo::dataManager.LoadDB("cards.cdb")) {
		std::fprintf(stderr, "cannot load cards.cdb: %s\n", ygo::dataManager.errmsg);
		return 1;
	}
	// anime, Rush and fan cards, as the game loads them
	FileSystem::TraversalDir("./expansions", [](const char* name, bool isdir) {
		if (isdir || std::strlen(name) < 4 || std::strcmp(name + std::strlen(name) - 4, ".cdb"))
			return;
		std::string path = std::string("./expansions/") + name;
		if (!ygo::dataManager.LoadDB(path.c_str()))
			std::fprintf(stderr, "warning: cannot load %s: %s\n", path.c_str(), ygo::dataManager.errmsg);
	});
	if (hand < 0)
		hand = (cards == RULE_RUSH) ? 4 : 5; // Rush Duel starts with 4 cards
	if (!ygo::dataManager.LoadStrings("strings.conf"))
		std::fprintf(stderr, "warning: strings.conf not found\n");
	if (lflist_index >= (long)ygo::deckManager._lfList.size()) {
		std::fprintf(stderr, "lflist index %ld out of range (0-%d)\n", lflist_index, (int)ygo::deckManager._lfList.size() - 1);
		return 1;
	}

	if (ai_level >= 0) {
		if (mode == MODE_TAG) {
			std::fprintf(stderr, "--ai works in single and match mode only\n");
			return 1;
		}
		if (ai_deck_file.empty()) {
			std::fprintf(stderr, "--ai needs --ai-deck\n");
			return 1;
		}
		std::ifstream in(ai_deck_file, std::ios::binary);
		if (!in) {
			std::fprintf(stderr, "cannot read %s\n", ai_deck_file.c_str());
			return 1;
		}
		std::stringstream text;
		text << in.rdbuf();
		std::istringstream deck_stream(text.str());
		ygo::Deck deck;
		ygo::DeckManager::LoadDeckFromStream(deck, deck_stream);
		if (deck.main.size() < 20) {
			std::fprintf(stderr, "%s has %d known main deck cards, needs at least 20\n", ai_deck_file.c_str(), (int)deck.main.size());
			return 1;
		}
		std::vector<uint32_t> codes;
		for (const auto& card : deck.main)
			codes.push_back(card->code);
		for (const auto& card : deck.extra)
			codes.push_back(card->code);
		uint32_t mainc = (uint32_t)codes.size();
		for (const auto& card : deck.side)
			codes.push_back(card->code);
		ygo::NetServer::SetAIOpponent(ai_level, codes, mainc, L"Computer");
	}

	if (seed >= 0)
		ygo::NetServer::SetDuelSeed((uint32_t)seed);

	ygo::HostInfo info;
	info.lflist = ygo::deckManager._lfList[lflist_index].hash;
	info.rule = (uint8_t)cards;
	info.mode = (uint8_t)mode;
	info.duel_rule = (uint8_t)duel_rule;
	info.no_check_deck = check_deck ? 0 : 1;
	info.no_shuffle_deck = shuffle_deck ? 0 : 1;
	info.start_lp = (int32_t)lp;
	info.start_hand = (uint8_t)hand;
	info.draw_count = (uint8_t)draw;
	info.time_limit = (uint16_t)time_limit;

	const char* mode_names[] = { "single", "match", "tag" };
	int rooms = 0;
	while (!g_stop) {
		if (!ygo::NetServer::StartDedicated((unsigned short)port, info, room_name, password)) {
			if (rooms == 0) {
				std::fprintf(stderr, "Port %ld is already in use or cannot be opened.\n", port);
				return 2;
			}
			// The old listener may still be closing; try again shortly.
			std::this_thread::sleep_for(std::chrono::milliseconds(500));
			continue;
		}
		++rooms;
		std::printf("Room %d open on port %ld (mode %s, LP %ld, lflist %ls)\n", rooms, port, mode_names[mode], lp,
		            ygo::deckManager._lfList[lflist_index].listName.c_str());
		if (ai_level >= 0) {
			const char* level_names[] = { "easy", "medium", "hard" };
			std::printf("Computer opponent: %s, deck %s\n", level_names[ai_level], ai_deck_file.c_str());
		}
		if (seed >= 0)
			std::printf("Fixed seed %ld: the duels are not random\n", seed);
		std::fflush(stdout);
		while (!g_stop && ygo::NetServer::IsRunning())
			std::this_thread::sleep_for(std::chrono::milliseconds(200));
		if (g_stop) {
			ygo::NetServer::StopServer();
			for (int w = 0; w < 50 && ygo::NetServer::IsRunning(); ++w)
				std::this_thread::sleep_for(std::chrono::milliseconds(100));
			break;
		}
		std::printf("Room %d closed\n", rooms);
		std::fflush(stdout);
		if (once)
			break;
	}
	std::printf("Server stopped\n");
	return 0;
}
