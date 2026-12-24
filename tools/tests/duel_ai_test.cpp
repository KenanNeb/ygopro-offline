// The built-in computer opponent (gframe/duel_ai.cpp) playing whole duels against itself.
// Checks:
//   - every level finishes duels with real decks: it always gives the engine an answer it accepts
//     (or gives up on that one question) and the duel never locks
//   - the levels really play differently: medium beats easy, hard beats easy, and hard is not weaker
//     than medium, over many duels with the same decks on both sides
//   - the computer does not throw its own Deck away (anime Final Attack Orders and cards like it), still
//     plays cards that only cost a part of it, and Final Attack Orders itself does what its text says
// Build and run from the repository root (after building ocgcore):
//   g++ -O2 -std=c++14 -o tools/tests/duel_ai_test tools/tests/duel_ai_test.cpp gframe/duel_ai.cpp \
//       bin/release/libocgcore.a bin/release/liblua.a -Ilua/src -lsqlite3 && tools/tests/duel_ai_test
#include "duel_harness.h"
#include "../../ocgcore/effect.h"

static int g_fail = 0;
static void check(bool ok, const char* what) {
	std::printf("%s %s\n", ok ? "ok  " : "FAIL", what);
	if(!ok) ++g_fail;
}

// 37 plain monsters and 3 copies of the card
static Deck deck_with(uint32_t code) {
	std::vector<uint32_t> plain;
	for(auto& entry : g_cards) {
		auto& cd = entry.second;
		if(cd.type == (TYPE_MONSTER | TYPE_NORMAL) && !cd.alias && !cd.rule_code && cd.code < 100000000 && cd.level <= 4 && cd.attack >= 1000)
			plain.push_back(cd.code);
	}
	std::sort(plain.begin(), plain.end());
	Deck d;
	d.name = std::to_string(code);
	for(int i = 0; i < 37; ++i)
		d.main.push_back(plain[i % 13]);
	d.main.insert(d.main.end(), 3, code);
	return d;
}

// Player 0 plays the card as soon as it can, like a person would (a Trap is set first). Returns whether it resolved, and how
// many cards each Deck had right after that.
static bool activate_by_hand(uint32_t code, uint32_t seed, size_t left[2]) {
	intptr_t pduel = create_duel(seed);
	field* f = ((duel*)pduel)->game_field;
	Deck d = deck_with(code);
	for(int p = 0; p < 2; ++p) {
		set_player_info(pduel, p, 8000, 5, 1);
		// the last cards are the top of the Deck
		for(auto c : d.main)
			new_card(pduel, p == 0 ? c : d.main[0], p, p, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	}
	start_duel(pduel, 5u << 16);
	ygo::DuelAI other(ygo::AI_LEVEL_MEDIUM, seed); // answers everything else
	static uint8_t msg[0x20000];
	std::vector<uint8_t> question;
	int retry = 0;
	bool activated = false, chained = false, resolved = false;
	for(int step = 0; step < 20000 && !resolved; ++step) {
		uint32_t r = process(pduel);
		int32_t len = get_message(pduel, msg);
		if((r & PROCESSOR_END) || f->infos.turn_id > 5)
			break;
		if(!(r & PROCESSOR_WAITING) || len <= 0)
			continue;
		if(!f->core.current_chain.empty())
			chained = activated;
		else if(chained) {
			resolved = true;
			break;
		}
		if(msg[0] == MSG_RETRY)
			++retry;
		else if(ygo::DuelAI::IsSelectMessage(msg[0])) {
			question.assign(msg, msg + len);
			retry = 0;
		} else
			continue;
		std::vector<uint8_t> answer;
		const bool idle = question[0] == MSG_SELECT_IDLECMD;
		if((idle || question[0] == MSG_SELECT_CHAIN) && question[1] == 0 && !retry) {
			auto& can = f->core.select_chains;
			for(size_t i = 0; i < can.size() && !activated; ++i)
				if(can[i].triggering_effect->get_handler()->data.code == code) {
					if(idle)
						answer = { 5, 0, (uint8_t)i, 0 };
					else
						answer = { (uint8_t)i, 0, 0, 0 };
					activated = true;
				}
		}
		if(answer.empty())
			answer = other.Respond(pduel, question.data(), question.size(), retry);
		uint8_t buf[SIZE_RETURN_VALUE] = {};
		std::memcpy(buf, answer.data(), std::min<size_t>(answer.size(), sizeof buf));
		set_responseb(pduel, buf);
	}
	for(int p = 0; p < 2; ++p)
		left[p] = f->player[p].list_main.size();
	end_duel(pduel);
	return resolved;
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

	// 3) the computer keeps its own Deck
	const uint32_t FINAL_ATTACK_ORDERS = 513000111, POT_OF_DESIRES = 35261759;
	const struct { uint32_t code; const char* name; } dumps[] = {
		{ FINAL_ATTACK_ORDERS, "Final Attack Orders (Anime)" },
		{ 513000118, "Underworld Circle (Anime)" },
		{ 511000381, "Wonder Cloud" },
		{ 511000784, "Card of Desperation" },
	};
	for(auto& dump : dumps) {
		int thrown = 0, decked = 0, duels = 0;
		for(int level = 0; level < 3; ++level)
			for(int r = 0; r < rounds; ++r) {
				// Joey's Deck does not hold any of these cards
				auto res = play(deck_with(dump.code), decks[2], level, 1, 70000 + r * 3 + level);
				++duels;
				if(res.deck_cut[0] >= 15) ++thrown;
				if(res.winner == 1 && res.reason == 2) ++decked;
			}
		std::printf("%s: %d duels, threw its own Deck away in %d, ran out of cards in %d\n", dump.name, duels, thrown, decked);
		check(thrown == 0, "the computer does not throw its own Deck away");
	}
	int paid = 0;
	for(int r = 0; r < rounds * 2; ++r)
		if(play(deck_with(POT_OF_DESIRES), decks[2], 1 + r % 2, 1, 80000 + r).deck_cut[0] >= 12)
			++paid;
	std::printf("Pot of Desires: played in %d of %d duels\n", paid, rounds * 2);
	check(paid > 0, "the computer still plays a card that costs only a part of its Deck");
	size_t left[2] = {};
	bool resolved = activate_by_hand(FINAL_ATTACK_ORDERS, 90000, left);
	std::printf("Final Attack Orders played by a person: Decks left %d and %d\n", (int)left[0], (int)left[1]);
	check(resolved && left[0] == 3 && left[1] == 3, "Final Attack Orders still leaves 3 cards in each Deck");
	std::printf("script errors reported by the engine: %d\n", g_script_errors);
	std::printf(g_fail ? "FAILED %d\n" : "PASSED\n", g_fail);
	return g_fail ? 1 : 0;
}
