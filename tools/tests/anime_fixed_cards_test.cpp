// The anime cards listed in tools/tests/anime_fixed_cards.txt (their scripts did not load at all before
// December 22, 2026: "(Pre-Errata)" cards with no script, cards that need EDOPro's proc_unofficial.lua,
// "Quiz Quest - Extra Stage" that calls Card.Type) playing whole duels with the built-in computer opponent.
// The cards are spread over 4 decks (filled up with two Normal Monsters), which play each other from both
// seats. Checks:
//   - every listed card is in the database and in one of the decks
//   - every listed card's script defines initial_effect once it is in a duel
//   - the duels end with a result, without locking up
//   - no Lua error comes from a card script in these duels (engine notices such as "recursive event trigger
//     detected" are counted, not failed)
// Build and run from the repository root (after building ocgcore):
//   g++ -O2 -std=c++14 -o tools/tests/anime_fixed_cards_test tools/tests/anime_fixed_cards_test.cpp gframe/duel_ai.cpp bin/release/libocgcore.a bin/release/liblua.a -Ilua/src -lsqlite3
//   tools/tests/anime_fixed_cards_test [rounds] [-v]
#include "duel_harness.h"
#include "../../ocgcore/interpreter.h"
#include "lua.h"

static int g_fail = 0;
static void check(bool ok, const char* what) {
	std::printf("%s %s\n", ok ? "ok  " : "FAIL", what);
	if(!ok) ++g_fail;
}

static int g_lua_errors = 0, g_notices = 0;
static uint32_t on_log(intptr_t pduel, uint32_t) {
	char buf[1024];
	get_log_message(pduel, buf);
	std::string m(buf);
	bool lua = m.find(".lua") != std::string::npos || m.find("attempt to") != std::string::npos ||
		m.find("CallCardFunction") != std::string::npos || m.find("stack overflow") != std::string::npos || m.find("EDOPro library") != std::string::npos;
	if(lua) ++g_lua_errors;
	else ++g_notices;
	if(lua || g_verbose)
		std::printf("  %s: %s\n", lua ? "lua error" : "notice", buf);
	return 0;
}

static constexpr uint32_t EXTRA_TYPES = TYPE_FUSION | TYPE_SYNCHRO | TYPE_XYZ | TYPE_LINK;

int main(int argc, char** argv) {
	std::setvbuf(stdout, nullptr, _IOLBF, 0);
	int rounds = argc > 1 ? std::atoi(argv[1]) : 3;
	g_verbose = argc > 2;
	init_engine();
	set_message_handler(on_log);

	std::ifstream in("tools/tests/anime_fixed_cards.txt");
	std::vector<uint32_t> codes;
	std::string line;
	int missing = 0;
	while(std::getline(in, line)) {
		if(line.empty() || line[0] == '#')
			continue;
		uint32_t code = (uint32_t)std::strtoul(line.c_str(), nullptr, 10);
		if(!g_cards.count(code)) {
			std::printf("  not in the database: %s\n", line.c_str());
			++missing;
			continue;
		}
		codes.push_back(code);
	}
	check(codes.size() >= 100 && missing == 0, "the listed cards are in the database");

	const int DECKS = 4;
	Deck decks[DECKS];
	int main_n = 0, extra_n = 0;
	for(auto code : codes) {
		if(g_cards[code].type & EXTRA_TYPES)
			decks[extra_n++ % DECKS].extra.push_back(code);
		else
			decks[main_n++ % DECKS].main.push_back(code);
	}
	const uint32_t filler[] = { 43096270, 69247929 }; // Alexandrite Dragon, Gene-Warped Warwolf
	bool placed = true;
	for(int i = 0; i < DECKS; ++i) {
		decks[i].name = "anime fixed cards " + std::to_string(i + 1);
		for(size_t k = 0; decks[i].main.size() < 40; ++k)
			decks[i].main.push_back(filler[k % 2]);
		placed = placed && decks[i].extra.size() <= 15;
	}
	check(placed && main_n + extra_n == (int)codes.size(), "every listed card is in one of the decks");

	// a card's script is loaded the moment the card is created; the class table cNNN then has initial_effect
	{
		intptr_t pduel = create_duel(1);
		set_player_info(pduel, 0, 8000, 5, 1);
		set_player_info(pduel, 1, 8000, 5, 1);
		int before = g_lua_errors;
		int no_effect = 0;
		lua_State* L = ((duel*)pduel)->lua->lua_state;
		for(auto code : codes) {
			new_card(pduel, code, 0, 0, (g_cards[code].type & EXTRA_TYPES) ? LOCATION_EXTRA : LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
			const auto& cd = g_cards[code];
			char name[24];
			std::snprintf(name, sizeof name, "c%u", cd.alias ? cd.alias : cd.code);
			lua_getglobal(L, name);
			bool ok = lua_istable(L, -1);
			if(ok) {
				lua_getfield(L, -1, "initial_effect");
				ok = lua_isfunction(L, -1);
				lua_pop(L, 1);
			}
			lua_pop(L, 1);
			if(!ok) {
				std::printf("  no initial_effect: %u\n", code);
				++no_effect;
			}
		}
		end_duel(pduel);
		check(no_effect == 0 && g_lua_errors == before, "every listed card's script loads and defines initial_effect");
	}

	int duels = 0, ended = 0, locked = 0;
	for(int r = 0; r < rounds; ++r) {
		for(int i = 0; i < DECKS; ++i) {
			for(int seat = 0; seat < 2; ++seat) {
				const Deck& a = decks[i];
				const Deck& b = decks[(i + 1) % DECKS];
				uint32_t seed = 1000u + (uint32_t)(r * 100 + i * 10 + seat);
				Result res = seat ? play(b, a, 1, 1, seed) : play(a, b, 1, 1, seed);
				++duels;
				if(res.locked) ++locked;
				else if(res.winner >= 0) ++ended;
			}
		}
	}
	std::printf("  %d duels: %d ended with a result, %d locked, %d reached the turn limit\n", duels, ended, locked, duels - ended - locked);
	std::printf("  engine notices: %d\n", g_notices);
	check(locked == 0, "no duel locks up");
	check(ended * 10 >= duels * 9, "at least 90% of the duels end with a result");
	check(g_lua_errors == 0, "no Lua errors from the cards' scripts");
	std::printf("%s\n", g_fail ? "FAILED" : "PASSED");
	return g_fail ? 1 : 0;
}
