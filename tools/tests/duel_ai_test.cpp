// The built-in computer opponent (gframe/duel_ai.cpp) playing whole duels against itself.
// Checks:
//   - every level finishes duels with real decks: it always gives the engine an answer it accepts
//     (or gives up on that one question) and the duel never locks
//   - the levels really play differently: medium beats easy, hard beats easy, and hard is not weaker
//     than medium, over many duels with the same decks on both sides
// Build and run from the repository root (after building ocgcore):
//   g++ -O2 -std=c++14 -o tools/tests/duel_ai_test tools/tests/duel_ai_test.cpp gframe/duel_ai.cpp \
//       bin/release/libocgcore.a bin/release/liblua.a -Ilua/src -lsqlite3 && tools/tests/duel_ai_test
#include "duel_harness.h"

static int g_fail = 0;
static void check(bool ok, const char* what) {
	std::printf("%s %s\n", ok ? "ok  " : "FAIL", what);
	if(!ok) ++g_fail;
}

int main(int argc, char** argv) {
	int rounds = argc > 1 ? std::atoi(argv[1]) : 6;
	g_verbose = argc > 2;
	init_engine();
	const char* paths[] = {
		"deck/Anime - Duel Monsters/Yugi Muto - Battle City Deck.ydk",
		"deck/Anime - Duel Monsters/Seto Kaiba - Battle City - Deck.ydk",
		"deck/Anime - Duel Monsters/Joey Wheeler - Battle City - Deck.ydk",
		"deck/Anime - Duel Monsters/Mai Valentine - Battle City - Deck.ydk",
		"deck/Community - Meta/ABC (via Danwolf) V0.1 (by YGOPRODeck Bot).ydk",
		"deck/Community - Meta/2016 Deskbots (via Lyoko Loco) V0.1 (by YGOPRODeck Bot).ydk",
	};
	std::vector<Deck> decks;
	for(auto* p : paths) {
		Deck d;
		if(load_ydk(p, d))
			decks.push_back(d);
		else
			std::printf("skip deck %s\n", p);
	}
	check(decks.size() >= 4, "test decks load");
	if(decks.size() < 2)
		return 1;
	const char* names[] = { "easy", "medium", "hard" };

	// 1) every level against every level, every deck: no duel locks
	int played = 0, locked = 0, finished = 0, retries = 0;
	uint32_t seed = 1000;
	for(int a = 0; a < 3; ++a)
		for(int b = 0; b < 3; ++b)
			for(size_t i = 0; i < decks.size(); ++i) {
				auto res = play(decks[i], decks[(i + 1) % decks.size()], a, b, ++seed);
				++played;
				retries += res.retries;
				if(res.locked) {
					++locked;
					std::printf("  locked: %s vs %s, %s vs %s, seed %u, turn %d\n", names[a], names[b],
						decks[i].name.c_str(), decks[(i + 1) % decks.size()].name.c_str(), seed, res.turns);
				}
				if(res.winner >= 0)
					++finished;
			}
	std::printf("duels %d, finished %d, locked %d, refused answers %d\n", played, finished, locked, retries);
	check(locked == 0, "no duel locks up");
	check(finished * 10 >= played * 9, "at least 90% of duels end with a result");

	// 2) strength: the same deck on both sides, both seats, several seeds
	auto score = [&](int strong, int weak) {
		int wins = 0, losses = 0;
		for(int r = 0; r < rounds; ++r)
			for(size_t i = 0; i < decks.size(); ++i)
				for(int seat = 0; seat < 2; ++seat) {
					uint32_t s = 50000 + (uint32_t)(r * 131 + i * 17 + seat);
					auto res = seat == 0 ? play(decks[i], decks[i], strong, weak, s) : play(decks[i], decks[i], weak, strong, s);
					if(res.winner == seat) ++wins;
					else if(res.winner == 1 - seat) ++losses;
				}
		std::printf("%s vs %s: %d wins, %d losses\n", names[strong], names[weak], wins, losses);
		return std::make_pair(wins, losses);
	};
	auto me = score(1, 0);
	auto he = score(2, 0);
	auto hm = score(2, 1);
	check(me.first > me.second * 3 / 2, "medium clearly beats easy");
	check(he.first > he.second * 2, "hard clearly beats easy");
	check(hm.first >= hm.second, "hard is at least as strong as medium");
	std::printf("script errors reported by the engine: %d\n", g_script_errors);
	std::printf(g_fail ? "FAILED %d\n" : "PASSED\n", g_fail);
	return g_fail ? 1 : 0;
}
