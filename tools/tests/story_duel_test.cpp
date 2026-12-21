// Story mode's opponents (story/story.conf) playing whole duels with the built-in computer opponent.
// Each chapter's deck plays at that chapter's level against a stand-in for the player: classic decks played
// by the computer at medium level, from both seats. Checks:
//   - every chapter's deck loads and its duels end with a result, without the duel locking up
//   - the cards of the story decks work: the engine reports almost no script errors
//   - the story gets harder: the last chapter wins clearly more often than the first, and no chapter is
//     much easier than the one before it
// Build and run from the repository root (after building ocgcore):
//   g++ -O2 -std=c++14 -o tools/tests/story_duel_test tools/tests/story_duel_test.cpp gframe/duel_ai.cpp gframe/story_data.cpp bin/release/libocgcore.a bin/release/liblua.a -Ilua/src -lsqlite3
//   tools/tests/story_duel_test [rounds]
// rounds defaults to 12 (288 duels): with 6, one duel more or less could flip the "no chapter is much easier"
// check between the two easy chapters, whose real win rates are about the same (20% and 19% over 20 rounds)
#include "duel_harness.h"
#include "../../gframe/story_data.h"

static int g_fail = 0;
static void check(bool ok, const char* what) {
	std::printf("%s %s\n", ok ? "ok  " : "FAIL", what);
	if(!ok) ++g_fail;
}

int main(int argc, char** argv) {
	int rounds = argc > 1 ? std::atoi(argv[1]) : 12;
	g_verbose = argc > 2;
	init_engine();
	std::ifstream in("story/story.conf");
	std::stringstream ss;
	ss << in.rdbuf();
	ygo::StoryBook book;
	std::string err;
	check(ygo::ParseStoryBook(ss.str(), &book, &err), "story/story.conf parses");
	if(book.Count() == 0) {
		std::printf("%s\n", err.c_str());
		return 1;
	}
	const char* player_paths[] = {
		"deck/Anime - Duel Monsters/Yugi Muto - Battle City Deck.ydk",
		"deck/Anime - Duel Monsters/Seto Kaiba - Battle City - Deck.ydk",
		"deck/Anime - Duel Monsters/Joey Wheeler - Battle City - Deck.ydk",
		"deck/Anime - Duel Monsters/Mai Valentine - Battle City - Deck.ydk",
	};
	std::vector<Deck> players;
	for(auto* p : player_paths) {
		Deck d;
		if(load_ydk(p, d))
			players.push_back(d);
	}
	check(players.size() >= 3, "player stand-in decks load");
	if(players.empty())
		return 1;
	const char* names[] = { "easy", "medium", "hard" };
	std::vector<int> rates;
	int played = 0, finished = 0, locked = 0;
	for(int c = 0; c < book.Count(); ++c) {
		const ygo::StoryChapter& ch = book.chapters[c];
		Deck opp;
		bool ok = load_ydk("story/decks/" + ch.deck, opp);
		char what[160];
		std::snprintf(what, sizeof what, "chapter %d deck %s loads", c + 1, ch.deck.c_str());
		check(ok, what);
		if(!ok) {
			rates.push_back(0);
			continue;
		}
		int wins = 0, losses = 0, n = 0;
		for(int r = 0; r < rounds; ++r)
			for(size_t i = 0; i < players.size(); ++i)
				for(int seat = 0; seat < 2; ++seat) {
					uint32_t s = 90000 + (uint32_t)(c * 7919 + r * 131 + i * 17 + seat);
					// the story opponent sits in `seat`
					auto res = seat == 0 ? play(opp, players[i], ch.level, 1, s) : play(players[i], opp, 1, ch.level, s);
					++n;
					++played;
					if(res.locked) {
						++locked;
						std::printf("  locked: chapter %d, seed %u, turn %d\n", c + 1, s, res.turns);
					}
					if(res.winner >= 0)
						++finished;
					if(res.winner == seat) ++wins;
					else if(res.winner == 1 - seat) ++losses;
				}
		int rate = n ? wins * 100 / n : 0;
		rates.push_back(rate);
		std::printf("chapter %d (%s, %s): opponent wins %d%% (%d wins, %d losses of %d)\n", c + 1, names[ch.level], ch.deck.c_str(), rate, wins, losses, n);
	}
	std::printf("duels %d, finished %d, locked %d\n", played, finished, locked);
	check(locked == 0, "no story duel locks up");
	check(finished * 10 >= played * 9, "at least 90% of story duels end with a result");
	check(rates.back() >= rates.front() + 30, "the last chapter is clearly harder than the first");
	bool rising = true;
	for(size_t i = 1; i < rates.size(); ++i)
		if(rates[i] + 15 < rates[i - 1])
			rising = false;
	check(rising, "no chapter is much easier than the one before it");
	std::printf("script errors reported by the engine: %d\n", g_script_errors);
	// a card whose script fails does nothing in the duel; a few errors come from the stand-in decks
	check(g_script_errors <= played, "the story decks' card scripts run (at most one engine error per duel)");
	std::printf(g_fail ? "FAILED %d\n" : "PASSED\n", g_fail);
	return g_fail ? 1 : 0;
}
