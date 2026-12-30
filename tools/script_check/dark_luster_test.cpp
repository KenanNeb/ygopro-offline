// "Dark Luster Magician" (260000107, a fan card in expansions/anime.cdb) in real duels.
// Checks:
//   - Fusion Summon with "Dark Magician" + "Black Luster Soldier" and nothing else; no other way to Summon it,
//     also not from the GY after a proper Fusion Summon
//   - 500 ATK for each "Dark Magician" and "Black Luster Soldier" in your GY, not in the opponent's
//   - banishing 1 card the opponent controls, once per turn, only in your own Main Phase
//   - after it destroys an opponent's monster by battle: "Dark Magician" from the GY; "Black Luster Soldier" only
//     after it was Ritual Summoned (rule for Ritual Monsters)
//   - negating a card or an effect from the GY and from the Spell & Trap Zone, in either player's turn, once per
//     turn; not from the Monster Zone or from the opponent's point of view
//   - whole duels between two computer players, with no script errors
// Build and run from the repository root:
//   g++ -O2 -std=c++17 -o tools/script_check/dark_luster_test tools/script_check/dark_luster_test.cpp gframe/duel_ai.cpp
//       bin/release/libocgcore.a bin/release/liblua.a -Ilua/src -lsqlite3 && tools/script_check/dark_luster_test
#include "../tests/duel_harness.h"
#include "../../ocgcore/card.h"
#include "../../ocgcore/effect.h"

static constexpr uint32_t LUSTER = 260000107;
static constexpr uint32_t DARK_MAGICIAN = 46986414, BLS = 5405694;
static constexpr uint32_t FILLER = 89631139;        // Blue-Eyes White Dragon, a Normal Monster
static constexpr uint32_t CYBER_DRAGON = 70095154;  // Effect Monster, no effect while it sits on the field
static constexpr uint32_t POT_OF_GREED = 55144522, POLYMERIZATION = 24094653, REBORN = 83764718;
static constexpr uint32_t BLACK_LUSTER_RITUAL = 55761792;
static constexpr uint32_t EXILED_FORCE = 74131780;  // Tributes itself: its effect is not on the field any more
static constexpr uint32_t BREAKER = 71413901;       // Breaker the Magical Warrior: just stands there

static int g_fail = 0, g_errors = 0;
static void check(bool ok, const char* what) {
	std::printf("%s %s\n", ok ? "ok  " : "FAIL", what);
	if(!ok) ++g_fail;
}
static uint32_t on_log(intptr_t pduel, uint32_t) {
	char buf[1024];
	get_log_message(pduel, buf);
	std::printf("  engine: %s\n", buf);
	++g_errors;
	return 0;
}

struct Duel {
	intptr_t p;
	field* f;
	// chains to make, in order: {player, card code}; every other chance to chain is passed
	std::vector<std::pair<int, uint32_t>> chain;
	// what each player was offered to chain: {player, card code}
	std::vector<std::pair<int, uint32_t>> offered;
	// cards to choose, by code, in order; what was offered at each choice
	std::vector<uint32_t> want;
	std::vector<std::vector<uint32_t>> choices;
	uint16_t at = 0;

	explicit Duel(int hand_size = 0) {
		p = create_duel(7);
		f = ((duel*)p)->game_field;
		for(int i = 0; i < 2; ++i) {
			set_player_info(p, i, 8000, hand_size, 1);
			for(int n = 0; n < 20; ++n) new_card(p, FILLER, i, i, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
		}
	}
	~Duel() { end_duel(p); }
	void add(uint32_t code, int player, int loc, int seq = 0, int pos = POS_FACEUP_ATTACK) {
		new_card(p, code, player, player, loc, seq, loc == LOCATION_HAND ? POS_FACEDOWN_DEFENSE : pos);
	}
	void start() { start_duel(p, (5u << 16) | DUEL_PSEUDO_SHUFFLE); run(); }
	bool was_offered(int player, uint32_t code) const {
		return std::find(offered.begin(), offered.end(), std::make_pair(player, code)) != offered.end();
	}
	static int count(const card_vector& list, uint32_t code, int pos = 0xff) {
		int n = 0;
		for(auto* c : list) if(c && c->data.code == code && (c->current.position & pos)) ++n;
		return n;
	}
	static int index_of(const card_vector& list, uint32_t code) {
		for(size_t i = 0; i < list.size(); ++i) if(list[i]->data.code == code) return (int)i;
		return -1;
	}
	int effect_index(uint32_t code) const {
		auto& chains = f->core.select_chains;
		for(size_t i = 0; i < chains.size(); ++i)
			if(chains[i].triggering_effect->get_handler()->data.code == code) return (int)i;
		return -1;
	}
	// goes on until a player has to choose what to do in the Main or Battle Phase
	void run() {
		static uint8_t msg[0x20000];
		for(int guard = 0; guard < 2000; ++guard) {
			uint32_t r = process(p);
			get_message(p, msg);
			at = 0;
			if(r & PROCESSOR_END) return;
			if(!(r & PROCESSOR_WAITING) || f->core.units.empty()) continue;
			auto& u = *f->core.units.begin();
			switch(u.type) {
			case PROCESSOR_SELECT_IDLECMD: case PROCESSOR_SELECT_BATTLECMD: at = u.type; return;
			case PROCESSOR_SELECT_PLACE: {
				uint8_t resp[3] = { (uint8_t)u.arg1, LOCATION_MZONE, 0 };
				uint32_t flag = (uint32_t)u.arg2;
				for(uint8_t s = 0; s < 16; ++s) {
					if((s & 7) > 4 || (flag & (1u << s))) continue;
					resp[1] = s < 8 ? LOCATION_MZONE : LOCATION_SZONE;
					resp[2] = s & 7;
					break;
				}
				set_responseb(p, resp);
				break;
			}
			case PROCESSOR_SELECT_UNSELECT_CARD: case PROCESSOR_SELECT_CARD: {
				auto& cards = f->core.select_cards;
				choices.emplace_back();
				for(auto* c : cards) choices.back().push_back(c->data.code);
				uint8_t min = u.type == PROCESSOR_SELECT_CARD ? std::max<uint8_t>(1, u.arg2 & 0xff) : 1;
				uint8_t resp[64] = { 0 };
				auto taken = [&](size_t n) { return std::find(resp + 1, resp + 1 + resp[0], (uint8_t)n) != resp + 1 + resp[0]; };
				for(size_t w = 0; w < want.size() && resp[0] < min; ) {
					size_t n = 0;
					while(n < cards.size() && (cards[n]->data.code != want[w] || taken(n))) ++n;
					if(n == cards.size()) { ++w; continue; }
					resp[++resp[0]] = (uint8_t)n;
					want.erase(want.begin() + w);
				}
				for(size_t n = 0; n < cards.size() && resp[0] < min; ++n)
					if(!taken(n)) resp[++resp[0]] = (uint8_t)n;
				set_responseb(p, resp);
				break;
			}
			case PROCESSOR_SELECT_CHAIN: {
				int player = u.arg1 & 0xff, pick = -1;
				for(auto& ch : f->core.select_chains)
					offered.emplace_back(player, ch.triggering_effect->get_handler()->data.code);
				if(!chain.empty() && chain[0].first == player && (pick = effect_index(chain[0].second)) >= 0)
					chain.erase(chain.begin());
				set_responsei(p, pick);
				break;
			}
			case PROCESSOR_SELECT_POSITION: set_responsei(p, POS_FACEUP_ATTACK); break;
			case PROCESSOR_SELECT_YESNO: case PROCESSOR_SELECT_EFFECTYN: set_responsei(p, 1); break;
			default: set_responsei(p, 0); break;
			}
		}
		check(false, "the duel goes on");
	}
	void answer(uint32_t value) { offered.clear(); set_responsei(p, value); run(); }
	bool activate(uint32_t code) {
		int i = effect_index(code);
		if(i < 0) return false;
		answer(((uint32_t)i << 16) | (at == PROCESSOR_SELECT_BATTLECMD ? 0 : 5));
		return true;
	}
	void attack_with(uint32_t code) {
		auto& list = f->core.attackable_cards;
		answer(((uint32_t)index_of(list, code) << 16) | 1);
	}
	bool offered_choice(uint32_t code) const {
		for(auto& c : choices) if(std::find(c.begin(), c.end(), code) != c.end()) return true;
		return false;
	}
	void to_battle_phase() { answer(6); }
	void end_turn() { answer(at == PROCESSOR_SELECT_BATTLECMD ? 3 : 7); }
};

static void fusion() {
	std::printf("-- Fusion Summon\n");
	{
		Duel d;
		d.add(LUSTER, 0, LOCATION_EXTRA, 0, POS_FACEDOWN_DEFENSE);
		d.add(POLYMERIZATION, 0, LOCATION_HAND);
		d.add(DARK_MAGICIAN, 0, LOCATION_HAND);
		d.add(BLS, 0, LOCATION_HAND);
		d.add(REBORN, 0, LOCATION_HAND);
		d.add(CYBER_DRAGON, 0, LOCATION_HAND);
		d.add(DARK_MAGICIAN, 1, LOCATION_GRAVE, 0, POS_FACEUP);
		d.start();
		check(d.activate(POLYMERIZATION), "Polymerization can be activated with both materials in the hand");
		auto& p0 = d.f->player[0];
		check(Duel::count(p0.list_mzone, LUSTER, POS_FACEUP) == 1, "it is Fusion Summoned");
		check(Duel::count(p0.list_grave, DARK_MAGICIAN) == 1 && Duel::count(p0.list_grave, BLS) == 1
			&& Duel::count(p0.list_hand, CYBER_DRAGON) == 1, "with these two and no other card");
		card* luster = nullptr;
		for(auto* c : p0.list_mzone) if(c && c->data.code == LUSTER) luster = c;
		if(!luster) return;
		check(luster->get_attack() == 4000, "3000 ATK + 500 for each of the two in your GY, not for the opponent's");
		check(luster->get_race() == (RACE_SPELLCASTER | RACE_WARRIOR), "it is a Spellcaster and a Warrior");
		d.choices.clear();
		check(d.activate(REBORN), "Monster Reborn");
		check(d.offered_choice(DARK_MAGICIAN) && !d.offered_choice(BLS), "Dark Magician can be revived, the Ritual Monster not");
		check(luster->get_attack() == 3500, "the ATK goes down with 1 of them out of the GY");
	}
	for(uint32_t other : { DARK_MAGICIAN, BLS }) {
		Duel d;
		d.add(LUSTER, 0, LOCATION_EXTRA, 0, POS_FACEDOWN_DEFENSE);
		d.add(POLYMERIZATION, 0, LOCATION_HAND);
		d.add(other, 0, LOCATION_HAND);
		d.add(CYBER_DRAGON, 0, LOCATION_HAND);
		d.start();
		check(d.effect_index(POLYMERIZATION) < 0, "not with only one of the two and another monster");
	}
	{
		Duel d;
		d.add(LUSTER, 0, LOCATION_MZONE, 0);
		card* c = d.f->player[0].list_mzone[0];
		c->summon_info = SUMMON_TYPE_FUSION;
		c->set_status(STATUS_PROC_COMPLETE, TRUE);
		d.add(REBORN, 0, LOCATION_HAND);
		d.add(POT_OF_GREED, 0, LOCATION_HAND);
		d.start();
		// into the GY after a proper Fusion Summon
		d.f->player[0].list_mzone[0] = nullptr;
		d.f->player[0].used_location &= ~1u;
		c->current.location = 0;
		c->current.controler = PLAYER_NONE;
		d.f->add_card(0, c, LOCATION_GRAVE, 0);
		c->set_status(STATUS_PROC_COMPLETE, TRUE);
		d.activate(POT_OF_GREED); // the list of what can be activated is made again
		check(Duel::count(d.f->player[0].list_grave, LUSTER) == 1 && d.effect_index(REBORN) < 0,
			"Monster Reborn cannot revive it: it must be Fusion Summoned");
	}
}

static void banish() {
	std::printf("-- Banish 1 card\n");
	Duel d;
	d.add(LUSTER, 0, LOCATION_MZONE, 0);
	d.add(CYBER_DRAGON, 0, LOCATION_MZONE, 1);
	d.add(FILLER, 1, LOCATION_MZONE, 0);
	d.add(POT_OF_GREED, 1, LOCATION_SZONE, 0, POS_FACEDOWN);
	d.start();
	auto& p1 = d.f->player[1];
	d.want = { POT_OF_GREED };
	check(d.activate(LUSTER), "it can be activated in your Main Phase");
	check(d.choices.size() == 1 && d.choices[0].size() == 2 && !d.offered_choice(CYBER_DRAGON) && !d.offered_choice(LUSTER),
		"any card the opponent controls can be the target, yours cannot");
	check(p1.list_szone[0] == nullptr && Duel::count(p1.list_remove, POT_OF_GREED) == 1, "the target is banished");
	check(d.effect_index(LUSTER) < 0, "once per turn");
	d.end_turn();
	check(d.f->infos.turn_player == 1 && !d.was_offered(0, LUSTER), "not in the opponent's turn");
	d.end_turn();
	check(d.activate(LUSTER) && Duel::count(p1.list_remove, FILLER) == 1, "in your next turn again");
}

static void battle() {
	std::printf("-- Destroys a monster by battle\n");
	for(int ritual = 0; ritual < 2; ++ritual) {
		Duel d;
		d.add(LUSTER, 0, LOCATION_MZONE, 0);
		d.add(DARK_MAGICIAN, 0, LOCATION_GRAVE, 0, POS_FACEUP);
		d.add(BLS, 0, LOCATION_GRAVE, 0, POS_FACEUP);
		d.add(CYBER_DRAGON, 0, LOCATION_GRAVE, 0, POS_FACEUP);
		d.add(FILLER, 1, LOCATION_MZONE, 0);
		if(ritual) for(auto* c : d.f->player[0].list_grave) if(c->data.code == BLS) c->set_status(STATUS_PROC_COMPLETE, TRUE);
		d.start();
		d.end_turn(); // no Battle Phase on the first turn of the duel
		d.end_turn();
		d.to_battle_phase();
		d.choices.clear();
		d.want = { FILLER, ritual ? BLS : DARK_MAGICIAN };
		d.chain = { { 0, LUSTER } };
		d.attack_with(LUSTER);
		auto& p0 = d.f->player[0];
		check(Duel::count(d.f->player[1].list_grave, FILLER) == 1 && d.f->player[1].lp == 7000, "4000 ATK beats Blue-Eyes White Dragon");
		check(Duel::count(p0.list_mzone, ritual ? BLS : DARK_MAGICIAN, POS_FACEUP) == 1,
			ritual ? "a \"Black Luster Soldier\" that was Ritual Summoned before comes back" : "\"Dark Magician\" is Special Summoned from the GY");
		check(d.offered_choice(BLS) == (ritual == 1) && !d.offered_choice(CYBER_DRAGON), ritual ? "both were offered, no other monster"
			: "a \"Black Luster Soldier\" that was never Ritual Summoned is not offered");
	}
	{
		Duel d;
		d.add(LUSTER, 0, LOCATION_MZONE, 0);
		d.add(CYBER_DRAGON, 0, LOCATION_GRAVE, 0, POS_FACEUP);
		d.add(CYBER_DRAGON, 1, LOCATION_MZONE, 0);
		d.start();
		d.end_turn();
		d.end_turn();
		d.to_battle_phase();
		d.attack_with(LUSTER);
		check(Duel::count(d.f->player[1].list_grave, CYBER_DRAGON) == 1 && !d.was_offered(0, LUSTER), "with neither in the GY there is nothing to Summon");
	}
}

static void negate(uint8_t zone) {
	std::printf("-- Negate from the %s\n", zone == LOCATION_GRAVE ? "GY" : zone == LOCATION_SZONE ? "Spell & Trap Zone" : "Monster Zone");
	Duel d;
	d.add(LUSTER, 0, zone, 0, zone == LOCATION_GRAVE ? POS_FACEUP : POS_FACEUP_ATTACK);
	d.add(POT_OF_GREED, 1, LOCATION_HAND);
	d.add(POT_OF_GREED, 1, LOCATION_HAND);
	d.add(EXILED_FORCE, 1, LOCATION_MZONE, 0);
	d.add(BREAKER, 1, LOCATION_MZONE, 1);
	d.add(POT_OF_GREED, 0, LOCATION_HAND);
	d.add(POT_OF_GREED, 0, LOCATION_HAND);
	d.start();
	auto& p1 = d.f->player[1];
	if(zone == LOCATION_MZONE) {
		d.end_turn();
		d.activate(POT_OF_GREED);
		check(!d.was_offered(0, LUSTER), "on the field as a monster it cannot negate");
		return;
	}
	check(d.activate(POT_OF_GREED) && d.was_offered(0, LUSTER), "it can also answer your own card, if you want");
	d.end_turn();
	size_t hand = p1.list_hand.size();
	d.chain = { { 0, LUSTER } };
	check(d.activate(POT_OF_GREED), "the opponent activates Pot of Greed");
	check(d.chain.empty() && p1.list_hand.size() == hand - 1 && Duel::count(p1.list_grave, POT_OF_GREED) == 1,
		"it is negated and destroyed: no cards are drawn");
	check(d.activate(POT_OF_GREED) && !d.was_offered(0, LUSTER) && p1.list_hand.size() == hand, "a second one the same turn is not");
	d.end_turn();
	d.end_turn();
	check(d.f->infos.turn_player == 1, "the opponent's next turn");
	d.chain = { { 0, LUSTER } };
	check(d.activate(EXILED_FORCE) && d.chain.empty(), "a monster effect can be negated, in the next turn again");
	check(Duel::count(p1.list_mzone, BREAKER) == 1 && Duel::count(p1.list_grave, EXILED_FORCE) == 1, "nothing else happens");
}

static void whole_duels(int rounds) {
	std::printf("-- Whole duels between two computer players\n");
	Deck a, b;
	a.name = "Dark Luster Magician";
	for(uint32_t c : { DARK_MAGICIAN, BLS, POLYMERIZATION, BLACK_LUSTER_RITUAL, REBORN, POT_OF_GREED, CYBER_DRAGON, FILLER,
	                   43096270u, 69247929u, 71413901u, 74131780u, 5318639u, 44095762u })
		a.main.insert(a.main.end(), 3, c);
	a.extra.insert(a.extra.end(), 3, LUSTER);
	b = a;
	int locked = 0, ended = 0;
	for(int i = 0; i < rounds; ++i) {
		Result r = play(a, b, i % 3, (i / 3) % 3, 500 + i);
		locked += r.locked;
		ended += r.winner >= 0;
	}
	std::printf("  %d duels, %d ended with a result, %d locked\n", rounds, ended, locked);
	check(locked == 0 && ended * 10 >= rounds * 9, "the duels end, none locks up");
}

int main() {
	std::setvbuf(stdout, nullptr, _IOLBF, 0);
	init_engine();
	set_message_handler(on_log);
	const card_data& cd = g_cards[LUSTER];
	check(cd.type == (TYPE_MONSTER | TYPE_EFFECT | TYPE_FUSION) && cd.level == 8 && cd.attack == 3000 && cd.defense == 2500
		&& cd.race == (RACE_SPELLCASTER | RACE_WARRIOR) && cd.attribute == ATTRIBUTE_DARK,
		"Level 8 DARK Spellcaster/Warrior Fusion Monster, ATK 3000 / DEF 2500");
	fusion();
	banish();
	battle();
	negate(LOCATION_GRAVE);
	negate(LOCATION_SZONE);
	negate(LOCATION_MZONE);
	whole_duels(60);
	check(g_errors == 0, "no script errors");
	std::printf(g_fail ? "FAILED %d\n" : "PASSED\n", g_fail);
	return g_fail ? 1 : 0;
}
