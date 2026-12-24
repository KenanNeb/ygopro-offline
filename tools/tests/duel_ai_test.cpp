// The built-in computer opponent (gframe/duel_ai.cpp) playing whole duels against itself.
// Checks:
//   - every level finishes duels with real decks: it always gives the engine an answer it accepts
//     (or gives up on that one question) and the duel never locks
//   - the levels really play differently: medium beats easy, hard beats easy, and hard is not weaker
//     than medium, over many duels with the same decks on both sides
//   - the computer does not throw its own Deck away (anime Final Attack Orders and cards like it), still
//     plays cards that only cost a part of it, and Final Attack Orders itself does what its text says
//   - the computer enters the button command of the anime Enemy Controller instead of pressing the first
//     button forever, and a person can still enter either command, also after wrong buttons
//   - a turn ends when an effect forces a monster of the computer to attack (it used to take the attack back
//     and be asked again, for ever), and a Kaiju Summoned under Remove Brainwashing does not hang the engine
//   - the computer answers "name a card" and "at least this total" questions instead of giving the duel up,
//     and anime cards that ask for a name offer cards to name
//   - a Synchro Summon of an anime Synchro Monster uses the player's own monsters (the opponent's only with a card
//     that allows it), every fitting set can be picked, and the search ends at once on a full field
//   - a Fusion Summon with many materials offers the cards that still fit and only those, and the search ends at
//     once however many are picked (it used to try every order of them)
// Build and run from the repository root (after building ocgcore):
//   g++ -O2 -std=c++14 -o tools/tests/duel_ai_test tools/tests/duel_ai_test.cpp gframe/duel_ai.cpp \
//       bin/release/libocgcore.a bin/release/liblua.a -Ilua/src -lsqlite3 && tools/tests/duel_ai_test
#include "duel_harness.h"
#include "../../ocgcore/effect.h"
#include <chrono>
#include <csignal>
#include <unistd.h>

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

struct ByHand {
	bool resolved = false;
	size_t deck[2] = {};      // cards in each Deck right after the card resolved
	int paid = 0;             // LP the player had to pay
	int destroyed = 0;        // monsters the opponent lost
	int must_tribute = 0;     // opponent's monsters the player can Tribute
	size_t presses = 0;       // options the player picked
};
// Player 0 plays the card as soon as it can, like a person would (a Trap is set first), and picks these options
// when it asks.
static ByHand activate_by_hand(uint32_t code, uint32_t seed, const std::vector<int>& options = {}) {
	ByHand res;
	int lp = 0, monsters = 0;
	auto opponent_monsters = [](field* f) {
		return (int)std::count_if(f->player[1].list_mzone.begin(), f->player[1].list_mzone.end(), [](card* pcard) { return pcard != nullptr; });
	};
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
	bool activated = false, chained = false;
	for(int step = 0; step < 20000 && !res.resolved; ++step) {
		uint32_t r = process(pduel);
		int32_t len = get_message(pduel, msg);
		if((r & PROCESSOR_END) || f->infos.turn_id > 5)
			break;
		if(!(r & PROCESSOR_WAITING) || len <= 0)
			continue;
		if(!f->core.current_chain.empty())
			chained = activated;
		else if(chained) {
			res.resolved = true;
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
					lp = f->player[0].lp;
					monsters = opponent_monsters(f);
				}
		}
		if(activated && question[0] == MSG_SELECT_OPTION && question[1] == 0 && res.presses < options.size())
			answer = { (uint8_t)options[res.presses++], 0, 0, 0 };
		if(answer.empty())
			answer = other.Respond(pduel, question.data(), question.size(), retry);
		uint8_t buf[SIZE_RETURN_VALUE] = {};
		std::memcpy(buf, answer.data(), std::min<size_t>(answer.size(), sizeof buf));
		set_responseb(pduel, buf);
	}
	for(int p = 0; p < 2; ++p)
		res.deck[p] = f->player[p].list_main.size();
	res.paid = lp - f->player[0].lp;
	res.destroyed = monsters - opponent_monsters(f);
	for(auto* pcard : f->player[1].list_mzone)
		if(pcard && pcard->is_affected_by_effect(EFFECT_EXTRA_RELEASE))
			++res.must_tribute;
	end_duel(pduel);
	return res;
}

// Player 0 has Remove Brainwashing face-up and Special Summons a Kaiju from the hand to player 1's field, by
// Tributing the monster there. Player 1 has Solemn Strike Set. Returns who controls the Kaiju afterwards, or -1
// when it is not on the field.
static int kaiju_under_remove_brainwashing(bool negate) {
	const uint32_t KUMONGOUS = 29726552, REMOVE_BRAINWASHING = 94739788, SOLEMN_STRIKE = 40605147, SUMMONED_SKULL = 70781052;
	intptr_t pduel = create_duel(1);
	field* f = ((duel*)pduel)->game_field;
	for(int p = 0; p < 2; ++p) {
		set_player_info(pduel, p, 8000, 0, 0);
		for(int i = 0; i < 10; ++i)
			new_card(pduel, SUMMONED_SKULL, p, p, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	}
	new_card(pduel, KUMONGOUS, 0, 0, LOCATION_HAND, 0, POS_FACEDOWN_DEFENSE);
	new_card(pduel, REMOVE_BRAINWASHING, 0, 0, LOCATION_SZONE, 2, POS_FACEUP_ATTACK);
	new_card(pduel, SUMMONED_SKULL, 1, 1, LOCATION_MZONE, 2, POS_FACEUP_ATTACK);
	new_card(pduel, SOLEMN_STRIKE, 1, 1, LOCATION_SZONE, 2, POS_FACEDOWN_DEFENSE);
	start_duel(pduel, 5u << 16);
	ygo::DuelAI other(ygo::AI_LEVEL_MEDIUM, 1); // answers everything else
	static uint8_t msg[0x20000];
	std::vector<uint8_t> question;
	int retry = 0;
	bool summoned = false;
	for(int step = 0; step < 20000; ++step) {
		uint32_t r = process(pduel);
		int32_t len = get_message(pduel, msg);
		if(r & PROCESSOR_END)
			break;
		if(!(r & PROCESSOR_WAITING) || len <= 0)
			continue;
		if(msg[0] == MSG_RETRY)
			++retry;
		else if(ygo::DuelAI::IsSelectMessage(msg[0])) {
			question.assign(msg, msg + len);
			retry = 0;
		} else
			continue;
		std::vector<uint8_t> answer;
		if(question[0] == MSG_SELECT_IDLECMD) {
			auto& can = f->core.spsummonable_cards;
			size_t i = 0;
			while(i < can.size() && can[i]->data.code != KUMONGOUS)
				++i;
			if(summoned || i == can.size() || retry)
				break;
			summoned = true;
			answer = { 1, 0, (uint8_t)i, 0 };
		} else if(question[0] == MSG_SELECT_CHAIN && !retry) {
			answer = { 0xff, 0xff, 0xff, 0xff };
			auto& can = f->core.select_chains;
			for(size_t i = 0; i < can.size() && negate; ++i)
				if(can[i].triggering_effect->get_handler()->data.code == SOLEMN_STRIKE)
					answer = { (uint8_t)i, 0, 0, 0 };
		} else
			answer = other.Respond(pduel, question.data(), question.size(), retry);
		uint8_t buf[SIZE_RETURN_VALUE] = {};
		std::memcpy(buf, answer.data(), std::min<size_t>(answer.size(), sizeof buf));
		set_responseb(pduel, buf);
	}
	int controller = summoned ? -1 : -2;
	for(int p = 0; p < 2; ++p)
		for(auto* pcard : f->player[p].list_mzone)
			if(pcard && pcard->data.code == KUMONGOUS)
				controller = p;
	end_duel(pduel);
	return controller;
}
// Player 0 has these monsters face-up and one Synchro Monster in the Extra Deck, player 1 has the other monsters.
// With `any_monster`, player 0 first activates the anime Trap Synchro Material (this turn every monster on the field can be
// used). Then player 0 Synchro Summons, picking the materials in `pick` in this order.
struct SynchroTry {
	bool can = false;                          // the Synchro Summon is offered
	std::vector<std::pair<int, uint32_t>> offered; // controller and code of every card offered as a material
	bool summoned = false;
	double seconds = 0;                        // the longest the engine took between two questions
};
static SynchroTry try_synchro(uint32_t synchro, const std::vector<uint32_t>& mine, const std::vector<uint32_t>& theirs,
	bool any_monster = false, std::vector<std::pair<int, uint32_t>> pick = {}) {
	const uint32_t SYNCHRO_MATERIAL_ANIME = 511002750, SUMMONED_SKULL = 70781052;
	SynchroTry res;
	intptr_t pduel = create_duel(1);
	field* f = ((duel*)pduel)->game_field;
	for(int p = 0; p < 2; ++p) {
		set_player_info(pduel, p, 8000, 0, 0);
		for(int i = 0; i < 10; ++i)
			new_card(pduel, SUMMONED_SKULL, p, p, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
		auto& monsters = p == 0 ? mine : theirs;
		for(size_t i = 0; i < monsters.size(); ++i)
			new_card(pduel, monsters[i], p, p, LOCATION_MZONE, (uint8_t)i, POS_FACEUP_ATTACK);
	}
	new_card(pduel, synchro, 0, 0, LOCATION_EXTRA, 0, POS_FACEDOWN_DEFENSE);
	if(any_monster)
		new_card(pduel, SYNCHRO_MATERIAL_ANIME, 0, 0, LOCATION_SZONE, 2, POS_FACEDOWN_DEFENSE);
	start_duel(pduel, 5u << 16);
	ygo::DuelAI other(ygo::AI_LEVEL_MEDIUM, 1); // answers everything else
	static uint8_t msg[0x20000];
	std::vector<uint8_t> question;
	int retry = 0;
	size_t picked = 0;
	auto last = std::chrono::steady_clock::now();
	for(int step = 0; step < 20000; ++step) {
		uint32_t r = process(pduel);
		int32_t len = get_message(pduel, msg);
		if(r & PROCESSOR_END)
			break;
		if(!(r & PROCESSOR_WAITING) || len <= 0)
			continue;
		auto now = std::chrono::steady_clock::now();
		res.seconds = std::max(res.seconds, std::chrono::duration<double>(now - last).count());
		if(msg[0] == MSG_RETRY)
			++retry;
		else if(ygo::DuelAI::IsSelectMessage(msg[0])) {
			question.assign(msg, msg + len);
			retry = 0;
		} else
			continue;
		if(retry > 5)
			break;
		std::vector<uint8_t> answer;
		if(question[0] == MSG_SELECT_IDLECMD) {
			if(any_monster && !f->core.select_chains.empty()) {
				answer = { 5, 0, 0, 0 };
			} else {
				auto& can = f->core.spsummonable_cards;
				if(can.empty() || res.can)
					break;
				res.can = true;
				answer = { 1, 0, 0, 0 };
			}
		} else if(question[0] == MSG_SELECT_UNSELECT_CARD) {
			auto& cards = f->core.select_cards;
			for(auto* pcard : cards)
				res.offered.emplace_back(pcard->current.controler, pcard->data.code);
			if(picked == pick.size()) {
				if(!question[2]) // the materials picked so far are not enough
					break;
				answer = { 0xff, 0xff, 0xff, 0xff };
			} else {
				size_t i = 0;
				while(i < cards.size() && !(cards[i]->current.controler == pick[picked].first && cards[i]->data.code == pick[picked].second))
					++i;
				if(i == cards.size())
					break;
				++picked;
				answer = { 1, (uint8_t)i };
			}
		} else
			answer = other.Respond(pduel, question.data(), question.size(), retry);
		uint8_t buf[SIZE_RETURN_VALUE] = {};
		std::memcpy(buf, answer.data(), std::min<size_t>(answer.size(), sizeof buf));
		set_responseb(pduel, buf);
		last = std::chrono::steady_clock::now();
	}
	for(auto* pcard : f->player[0].list_mzone)
		if(pcard && pcard->data.code == synchro)
			res.summoned = true;
	std::sort(res.offered.begin(), res.offered.end());
	res.offered.erase(std::unique(res.offered.begin(), res.offered.end()), res.offered.end());
	end_duel(pduel);
	return res;
}


// Player 0 has these monsters face-up, the hand and Polymerization, and one Fusion Monster in the Extra Deck. Player 0
// Fusion Summons it, picking the materials in `pick` in this order.
struct FusionTry {
	bool can = false;             // Polymerization can be activated
	std::vector<uint32_t> offered; // the cards offered after the last pick
	bool summoned = false;
	size_t used = 0;              // cards that left the field and the hand as materials
	double seconds = 0;           // the longest the engine took between two questions
};
static FusionTry try_fusion(uint32_t fusion, const std::vector<uint32_t>& mine, const std::vector<uint32_t>& hand, const std::vector<uint32_t>& pick) {
	const uint32_t POLYMERIZATION = 24094653, SUMMONED_SKULL = 70781052;
	FusionTry res;
	intptr_t pduel = create_duel(1);
	field* f = ((duel*)pduel)->game_field;
	for(int p = 0; p < 2; ++p) {
		set_player_info(pduel, p, 8000, 0, 0);
		for(int i = 0; i < 10; ++i)
			new_card(pduel, SUMMONED_SKULL, p, p, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	}
	for(size_t i = 0; i < mine.size(); ++i)
		new_card(pduel, mine[i], 0, 0, LOCATION_MZONE, (uint8_t)i, POS_FACEUP_ATTACK);
	for(auto code : hand)
		new_card(pduel, code, 0, 0, LOCATION_HAND, 0, POS_FACEDOWN);
	new_card(pduel, POLYMERIZATION, 0, 0, LOCATION_HAND, 0, POS_FACEDOWN);
	new_card(pduel, fusion, 0, 0, LOCATION_EXTRA, 0, POS_FACEDOWN_DEFENSE);
	start_duel(pduel, 5u << 16);
	ygo::DuelAI other(ygo::AI_LEVEL_MEDIUM, 1); // answers everything else
	static uint8_t msg[0x20000];
	std::vector<uint8_t> question;
	int retry = 0;
	size_t picked = 0;
	auto last = std::chrono::steady_clock::now();
	for(int step = 0; step < 20000 && !res.summoned; ++step) {
		uint32_t r = process(pduel);
		int32_t len = get_message(pduel, msg);
		for(auto* pcard : f->player[0].list_mzone)
			if(pcard && pcard->data.code == fusion) {
				res.summoned = true;
				res.used = pcard->material_cards.size();
			}
		if(r & PROCESSOR_END)
			break;
		if(!(r & PROCESSOR_WAITING) || len <= 0)
			continue;
		auto now = std::chrono::steady_clock::now();
		res.seconds = std::max(res.seconds, std::chrono::duration<double>(now - last).count());
		if(msg[0] == MSG_RETRY)
			++retry;
		else if(ygo::DuelAI::IsSelectMessage(msg[0])) {
			question.assign(msg, msg + len);
			retry = 0;
		} else
			continue;
		if(retry > 5)
			break;
		std::vector<uint8_t> answer;
		if(question[0] == MSG_SELECT_IDLECMD) {
			auto& chains = f->core.select_chains;
			size_t i = 0;
			while(i < chains.size() && chains[i].triggering_effect->get_handler()->data.code != POLYMERIZATION)
				++i;
			if(i == chains.size() || res.can)
				break;
			res.can = true;
			answer = { 5, 0, (uint8_t)i, 0 };
		} else if(question[0] == MSG_SELECT_UNSELECT_CARD) {
			auto& cards = f->core.select_cards;
			res.offered.clear();
			for(auto* pcard : cards)
				res.offered.push_back(pcard->data.code);
			if(picked == pick.size()) {
				if(!question[2]) // the materials picked so far are not enough
					break;
				answer = { 0xff, 0xff, 0xff, 0xff };
			} else {
				size_t i = std::find(res.offered.begin(), res.offered.end(), pick[picked]) - res.offered.begin();
				if(i == cards.size())
					break;
				++picked;
				answer = { 1, (uint8_t)i };
			}
		} else
			answer = other.Respond(pduel, question.data(), question.size(), retry);
		uint8_t buf[SIZE_RETURN_VALUE] = {};
		std::memcpy(buf, answer.data(), std::min<size_t>(answer.size(), sizeof buf));
		set_responseb(pduel, buf);
		last = std::chrono::steady_clock::now();
	}
	std::sort(res.offered.begin(), res.offered.end());
	end_duel(pduel);
	return res;
}

static const char* g_hang = "";
static void engine_hangs(int) {
	if(write(1, g_hang, std::strlen(g_hang))) {}
	_exit(1);
}

int main(int argc, char** argv) {
	int rounds = argc > 1 ? std::atoi(argv[1]) : 6;
	g_verbose = argc > 2;
	std::setvbuf(stdout, nullptr, _IOLBF, 1 << 16); // engine_hangs() leaves without flushing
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
	auto orders = activate_by_hand(FINAL_ATTACK_ORDERS, 90000);
	std::printf("Final Attack Orders played by a person: Decks left %d and %d\n", (int)orders.deck[0], (int)orders.deck[1]);
	check(orders.resolved && orders.deck[0] == 3 && orders.deck[1] == 3, "Final Attack Orders still leaves 3 cards in each Deck");

	// 4) Enemy Controller (Anime) asks for a command on 8 buttons until it gets one it knows
	const uint32_t ENEMY_CONTROLLER = 511000604;
	const char* kaiba[] = {
		"deck/Anime - Duel Monsters/Seto Kaiba - Battle City - Deck.ydk",
		"deck/Anime - Duel Monsters/[Manga] Seto Kaiba - Battle City - Deck.ydk",
		"deck/Anime - Duel Monsters/[Movie] Seto Kaiba - Pyramid of Light - Deck.ydk",
	};
	for(int level = 0; level < 3; ++level) {
		int duels = 0, frozen = 0, longest = 0;
		auto count = [&](const Result& res) {
			++duels;
			frozen += res.locked;
			longest = std::max(longest, res.repeats);
		};
		for(int r = 0; r < rounds; ++r) {
			for(auto* path : kaiba) {
				Deck d;
				if(load_ydk(path, d))
					count(play(d, d, level, level, 100000 + r));
				else
					check(false, path);
			}
			// Joey's Deck does not hold the card
			count(play(deck_with(ENEMY_CONTROLLER), decks[2], level, 1, 110000 + r));
		}
		std::printf("Enemy Controller, %s: %d duels, frozen %d, longest run of one question %d\n", names[level], duels, frozen, longest);
		check(frozen == 0, "no duel freezes on Enemy Controller");
		// 5 buttons destroy the target
		check(longest >= 5 || level == ygo::AI_LEVEL_EASY, "the computer plays Enemy Controller and enters its command");
	}
	auto up = activate_by_hand(ENEMY_CONTROLLER, 120000, { 7, 6, 0, 0, 1, 2, 3, 4 });
	std::printf("Enemy Controller, Up Left Down Right A: %d buttons, paid %d LP, destroyed %d\n", (int)up.presses, up.paid, up.destroyed);
	check(up.resolved && up.presses == 8 && up.paid == 1000 && up.destroyed == 1 && up.must_tribute == 0, "a person's first command destroys the target");
	auto left = activate_by_hand(ENEMY_CONTROLLER, 120000, { 5, 2, 1, 3, 4, 5 });
	std::printf("Enemy Controller, Left Right A B: %d buttons, paid %d LP, destroyed %d, can Tribute %d\n", (int)left.presses, left.paid, left.destroyed, left.must_tribute);
	check(left.resolved && left.presses == 6 && left.paid == 1000 && left.destroyed == 0 && left.must_tribute == 1, "a person's second command lets them Tribute the target");

	// 5) a turn ends when an effect forces the computer to attack. These Decks hold Interrupted Kaiju Slumber (the
	// Kaijus must attack) or the anime Golden Castle of Stromberg. Hard is the level that takes losing attacks back.
	const char* forced[] = {
		"deck/Community - Non-Meta/Kaiju-Toons (via Kyle Riske) V0.1 (by YGOPRODeck Bot).ydk",
		"deck/Community - Non-Meta/Nekroz-Kaiju (via _vinxek_) V0.1 (by YGOPRODeck Bot).ydk",
		"deck/Community - Non-Meta/RUKT (via thomasihkim) V0.1 (by YGOPRODeck Bot).ydk",
		"deck/Anime - Duel Monsters/Zigfried von Schroeder - Anime - Deck.ydk",
	};
	for(int other : { 2, 1 }) {
		int duels = 0, endless = 0, longest = 0;
		for(auto* path : forced) {
			Deck d;
			if(!load_ydk(path, d)) {
				check(false, path);
				continue;
			}
			for(int r = 0; r < rounds * 2; ++r) {
				auto res = play(d, d, 2, other, 130000 + r);
				++duels;
				endless += res.locked;
				longest = std::max(longest, res.longest_turn);
			}
		}
		std::printf("Forced attacks, hard vs %s: %d duels, never ending turns %d, most questions in one turn %d\n", names[other], duels, endless, longest);
		check(endless == 0, "every turn ends when a monster must attack");
	}
	std::signal(SIGALRM, engine_hangs);
	g_hang = "FAIL the engine does not hang on a Kaiju Summoned under Remove Brainwashing\n";
	alarm(60);
	const int kept = kaiju_under_remove_brainwashing(false), negated = kaiju_under_remove_brainwashing(true);
	alarm(0);
	std::printf("Kaiju under Remove Brainwashing: controlled by player %d, after Solemn Strike %d\n", kept, negated);
	check(kept == 0 && negated == -1, "Remove Brainwashing gives the Kaiju back once it is Summoned, and Solemn Strike destroys it");

	// 6) questions the computer used to answer wrongly until it gave the duel up
	const struct { uint32_t code; const char* name; } namers[] = {
		{ 511000693, "Hand Control" },
		{ 511002417, "Decisive Power of Absolute Destiny" },
	};
	for(auto& namer : namers) {
		auto res = activate_by_hand(namer.code, 140000);
		std::printf("%s played by a person: %s\n", namer.name, res.resolved ? "a card can be named" : "no card can be named");
		check(res.resolved, "an anime card that asks for a name accepts one");
	}
	int duels = 0, gave_up = 0, refused = 0;
	auto count = [&](const Result& res) {
		++duels;
		gave_up += res.locked;
		refused += res.retries;
	};
	// name a card (18486927 Ancient Gear Gadget: a Gadget with another name, 650000006 Performapal Bot-Eyes Lizard)
	for(uint32_t code : { 511000693u, 511000836u, 511002417u, 511005010u, 650000006u, 18486927u })
		for(int level = 0; level < 3; ++level)
			for(int r = 0; r < rounds; ++r)
				count(play(deck_with(code), decks[2], level, 1, 150000 + r));
	// choose monsters with at least this much ATK (Ferret Flames)
	Deck yang_zing;
	if(load_ydk("deck/Community - Non-Meta/Yang-Zing (via Seabottom) V0.1 (by YGOPRODeck Bot).ydk", yang_zing))
		for(int level = 0; level < 3; ++level)
			for(int r = 0; r < rounds * 2; ++r)
				count(play(yang_zing, yang_zing, level, level, 160000 + r));
	else
		check(false, "Yang-Zing Deck loads");
	std::printf("Named cards and totals: %d duels, refused answers %d, gave up %d\n", duels, refused, gave_up);
	check(gave_up == 0 && refused == 0, "the computer answers these questions and never gives up");

	// 7) Synchro Summons of anime Synchro Monsters. Power Tool Dragon is Level 7: 1 Tuner + 1 or more non-Tuners.
	const uint32_t POWER_TOOL_DRAGON = 511600116, TUNER = 74093656; // Tune Warrior, Level 3
	const uint32_t LV1 = 1929294, LV2 = 756652, LV3 = 32864, LV4 = 549481; // Normal Monsters
	g_hang = "FAIL the search for Synchro materials ends (10 monsters, no fitting Levels)\n";
	std::signal(SIGALRM, engine_hangs);
	alarm(60);
	typedef std::vector<std::pair<int, uint32_t>> Cards;
	auto own = try_synchro(POWER_TOOL_DRAGON, { TUNER, LV4 }, { LV4, LV4 }, false, { { 0, TUNER }, { 0, LV4 } });
	check(own.can && own.summoned && own.offered == Cards({ { 0, LV4 }, { 0, TUNER } }), "a Synchro Summon offers the player's own monsters only");
	check(!try_synchro(POWER_TOOL_DRAGON, { TUNER }, { LV4 }).can, "the opponent's monster cannot be used as a Synchro material");
	auto any = try_synchro(POWER_TOOL_DRAGON, { TUNER }, { LV4 }, true, { { 0, TUNER }, { 1, LV4 } });
	check(any.can && any.summoned, "the anime Synchro Material lets the player use the opponent's monster");
	for(auto& materials : { Cards({ { 0, TUNER }, { 0, LV4 } }), Cards({ { 0, TUNER }, { 0, LV2 }, { 0, LV1 }, { 0, LV1 } }), Cards({ { 0, TUNER }, { 0, LV1 }, { 0, LV2 }, { 0, LV1 } }) })
		check(try_synchro(POWER_TOOL_DRAGON, { TUNER, LV1, LV1, LV2, LV4 }, {}, false, materials).summoned, "every fitting set of materials can be picked, in any order");
	auto wrong = try_synchro(POWER_TOOL_DRAGON, { TUNER, LV1, LV1, LV2, LV4 }, {}, false, { { 0, TUNER }, { 0, LV1 }, { 0, LV4 } });
	check(wrong.can && !wrong.summoned, "a set whose Levels do not add up cannot be picked");
	// nothing fits (3 + 3 = 6, 3 + 3 + 3 = 9): the search has to try everything
	for(bool all : { false, true }) {
		auto full = try_synchro(POWER_TOOL_DRAGON, { TUNER, LV3, LV3, LV3, LV3 }, { LV3, LV3, LV3, LV3, LV3 }, all);
		std::printf("Synchro search over a full field%s: %.2f seconds\n", all ? ", every monster usable" : "", full.seconds);
		check(!full.can && full.seconds < 2, "the search for Synchro materials ends quickly");
	}
	alarm(0);
	// 8) Fusion Summons with a material that repeats. Frightfur Sabre-Tooth: 1 "Frightfur" Fusion Monster + 1 or more
	// "Fluffal" or "Edge Imp" monsters, from our own library and from the anime cards' one. With one Frightfur monster
	// picked, the other two do not fit any more.
	const uint32_t CHIMERA = 83866861, DAREDEVIL = 91034681;
	const uint32_t DOG = 39246582, OWL = 65331686, RABBIT = 38124994, SABRES = 30068120, CHAIN = 61173621;
	const std::vector<uint32_t> field = { CHIMERA, DAREDEVIL, CHIMERA };
	const std::vector<uint32_t> hand = { DOG, DOG, DOG, OWL, OWL, OWL, RABBIT, RABBIT, RABBIT, SABRES, SABRES, SABRES, CHAIN, CHAIN };
	g_hang = "FAIL the search for Fusion materials ends (14 cards picked)\n";
	alarm(60);
	for(uint32_t sabre_tooth : { 80889750, 511002228 }) {
		const char* name = sabre_tooth == 80889750 ? "Frightfur Sabre-Tooth" : "Frightfur Sabre-Tooth (Anime)";
		std::printf("%s:\n", name);
		check(try_fusion(sabre_tooth, field, { DOG }, { DAREDEVIL, DOG }).used == 2, "a Fusion Summon with the fewest materials");
		check(!try_fusion(sabre_tooth, field, {}, {}).can && !try_fusion(sabre_tooth, {}, hand, {}).can, "no Fusion Summon without one of the materials");
		auto first = try_fusion(sabre_tooth, field, { DOG, OWL }, {});
		check(first.offered == std::vector<uint32_t>({ DOG, OWL, CHIMERA, CHIMERA, DAREDEVIL }), "every material is offered first");
		// 13 of the 14 are picked after the Fusion Monster: the last one still fits, the other Fusion Monsters do not
		std::vector<uint32_t> pick = { CHIMERA };
		pick.insert(pick.end(), hand.begin(), hand.end() - 1);
		auto many = try_fusion(sabre_tooth, field, hand, pick);
		check(many.offered == std::vector<uint32_t>({ CHAIN }), "after many picks only the cards that still fit are offered");
		check(many.summoned && many.used == 14, "a Fusion Summon with 14 materials");
		// the Fusion Monster picked last
		std::rotate(pick.begin(), pick.begin() + 1, pick.end());
		auto last = try_fusion(sabre_tooth, field, hand, pick);
		check(last.summoned && last.used == 14, "the materials can be picked in another order");
		std::printf("Fusion search with 13 cards picked: %.2f seconds\n", std::max(many.seconds, last.seconds));
		check(std::max(many.seconds, last.seconds) < 2, "the search for Fusion materials ends quickly");
	}
	alarm(0);
	std::printf("script errors reported by the engine: %d\n", g_script_errors);
	std::printf(g_fail ? "FAILED %d\n" : "PASSED\n", g_fail);
	return g_fail ? 1 : 0;
}
