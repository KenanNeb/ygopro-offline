// "The Great Gallant Bandit" (24203749, expansions/anime.cdb, BETB-EN027) in real duels.
// Checks:
//   - Tribute Summon: while you control no monsters, monsters in your hand and on the opponent's field can be
//     Tributed (not Spells, not the card itself), but not to Set it; with a monster on your field, only your
//     own field counts, as for any Level 10 monster
//   - negating: an effect the opponent activates in the hand (a hand trap, a card that stays in the hand and is
//     then destroyed) or in the GY; not a card activated on the field, not when the Bandit was only placed
//     there (not Normal Summoned), and once per turn, also with a second Bandit
//   - Battle Phase: reveal the hand, the opponent's monsters go to Defense Position; in either player's Battle
//     Phase, not in the Main Phase, not with an empty hand, and once per turn, also with a second Bandit
// Build and run from the repository root:
//   g++ -O2 -std=c++17 -o tools/script_check/gallant_bandit_test tools/script_check/gallant_bandit_test.cpp gframe/duel_ai.cpp
//       bin/release/libocgcore.a bin/release/liblua.a -Ilua/src -lsqlite3 && tools/script_check/gallant_bandit_test
#include "../tests/duel_harness.h"
#include "../../ocgcore/card.h"
#include "../../ocgcore/effect.h"

static constexpr uint32_t BANDIT = 24203749;
static constexpr uint32_t FILLER = 89631139;        // Blue-Eyes White Dragon, a Normal Monster
static constexpr uint32_t CYBER_DRAGON = 70095154;  // Effect Monster, no effect while it sits on the field
static constexpr uint32_t POT_OF_GREED = 55144522, MST = 5318639;
static constexpr uint32_t VEILER = 97268402;        // hand trap: goes to the GY as a cost
static constexpr uint32_t NESSIE = 70711847;        // activates in the hand and stays there
static constexpr uint32_t BREAKTHROUGH = 78474168;  // activates in the GY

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
	std::vector<uint32_t> tribute_choices;
	std::vector<uint32_t> tributes; // cards to Tribute, by code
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
			case PROCESSOR_SELECT_TRIBUTE_P: {
				uint8_t resp[64] = { 0 };
				tribute_choices.clear();
				for(auto* c : f->core.select_cards) tribute_choices.push_back(c->data.code);
				for(uint32_t code : tributes)
					for(size_t i = 0; i < f->core.select_cards.size(); ++i) {
						if(f->core.select_cards[i]->data.code != code) continue;
						if(std::find(resp + 1, resp + 1 + resp[0], (uint8_t)i) != resp + 1 + resp[0]) continue;
						resp[++resp[0]] = (uint8_t)i;
						break;
					}
				set_responseb(p, resp);
				break;
			}
			case PROCESSOR_SELECT_CARD: {
				uint8_t min = std::max<uint8_t>(1, u.arg2 & 0xff);
				uint8_t resp[64] = { min };
				for(uint8_t i = 0; i < min; ++i) resp[i + 1] = i;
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
	bool can_summon(uint32_t code) const { return index_of(f->core.summonable_cards, code) >= 0; }
	bool can_set(uint32_t code) const { return index_of(f->core.msetable_cards, code) >= 0; }
	void summon(uint32_t code, std::vector<uint32_t> with) {
		tributes = with;
		answer((uint32_t)index_of(f->core.summonable_cards, code) << 16);
	}
	bool activate(uint32_t code) {
		int i = effect_index(code);
		if(i < 0) return false;
		answer(((uint32_t)i << 16) | (at == PROCESSOR_SELECT_BATTLECMD ? 0 : 5));
		return true;
	}
	void to_battle_phase() { answer(6); }
	void end_turn() { answer(at == PROCESSOR_SELECT_BATTLECMD ? 3 : 7); }
};

static void tribute_summon() {
	std::printf("-- Tribute Summon\n");
	{
		Duel d;
		d.add(BANDIT, 0, LOCATION_HAND);
		d.add(CYBER_DRAGON, 0, LOCATION_HAND);
		d.add(MST, 0, LOCATION_HAND);
		d.add(VEILER, 1, LOCATION_MZONE, 0);
		d.add(FILLER, 1, LOCATION_MZONE, 1, POS_FACEDOWN_DEFENSE);
		d.start();
		check(d.can_summon(BANDIT), "you control no monsters: it can be Summoned");
		check(!d.can_set(BANDIT), "but it cannot be Set that way");
		d.summon(BANDIT, { CYBER_DRAGON, VEILER });
		auto choices = d.tribute_choices;
		std::sort(choices.begin(), choices.end());
		std::vector<uint32_t> want { CYBER_DRAGON, FILLER, VEILER };
		std::sort(want.begin(), want.end());
		// the turn player draws no card on the first turn, so the hand has exactly 1 other monster
		check(choices == want, "Tributes offered: the monster in the hand and both of the opponent's");
		auto& p0 = d.f->player[0];
		auto& p1 = d.f->player[1];
		check(Duel::count(p0.list_mzone, BANDIT, POS_FACEUP_ATTACK) == 1, "it is on your field, face-up");
		check(Duel::count(p0.list_grave, CYBER_DRAGON) == 1 && Duel::count(p1.list_grave, VEILER) == 1,
			"both Tributes are in their owners' GYs");
		check(Duel::count(p1.list_mzone, FILLER) == 1, "the opponent's other monster stays");
	}
	{
		Duel d;
		d.add(BANDIT, 0, LOCATION_HAND);
		d.add(CYBER_DRAGON, 0, LOCATION_HAND);
		d.add(CYBER_DRAGON, 0, LOCATION_HAND);
		d.start();
		check(d.can_summon(BANDIT), "2 monsters in the hand are enough");
	}
	{
		Duel d;
		d.add(BANDIT, 1, LOCATION_HAND);
		d.add(BANDIT, 0, LOCATION_HAND);
		d.add(CYBER_DRAGON, 0, LOCATION_HAND);
		d.start();
		check(!d.can_summon(BANDIT), "1 other monster is not enough: it does not Tribute itself");
	}
	{
		Duel d;
		d.add(BANDIT, 0, LOCATION_HAND);
		d.add(CYBER_DRAGON, 0, LOCATION_HAND);
		d.add(FILLER, 0, LOCATION_MZONE, 0);
		d.add(VEILER, 1, LOCATION_MZONE, 0);
		d.start();
		check(!d.can_summon(BANDIT), "with 1 monster on your field, the hand and the opponent's field do not count");
	}
	{
		Duel d;
		d.add(BANDIT, 0, LOCATION_HAND);
		d.add(CYBER_DRAGON, 0, LOCATION_HAND);
		d.add(FILLER, 0, LOCATION_MZONE, 0);
		d.add(FILLER, 0, LOCATION_MZONE, 1);
		d.add(VEILER, 1, LOCATION_MZONE, 0);
		d.start();
		check(d.can_summon(BANDIT) && d.can_set(BANDIT), "with 2 monsters on your field, the usual Tribute Summon or Set");
		d.summon(BANDIT, { FILLER, FILLER });
		check(d.tribute_choices.size() <= 2 && Duel::count(d.f->player[0].list_grave, FILLER) == 2,
			"which Tributes those 2");
	}
}

static void negate_in_hand_and_gy() {
	std::printf("-- Negate: hand trap, then the opponent's turn\n");
	Duel d;
	d.add(BANDIT, 0, LOCATION_HAND);
	d.add(CYBER_DRAGON, 0, LOCATION_HAND);
	d.add(CYBER_DRAGON, 0, LOCATION_HAND);
	d.add(POT_OF_GREED, 0, LOCATION_HAND);
	d.add(VEILER, 1, LOCATION_HAND);
	d.add(VEILER, 1, LOCATION_HAND);
	d.add(NESSIE, 1, LOCATION_HAND);
	d.add(POT_OF_GREED, 1, LOCATION_HAND);
	d.add(BREAKTHROUGH, 1, LOCATION_GRAVE, 0, POS_FACEUP);
	d.start();
	auto& p0 = d.f->player[0];
	auto& p1 = d.f->player[1];
	d.chain = { { 1, VEILER }, { 0, BANDIT } };
	d.summon(BANDIT, { CYBER_DRAGON, CYBER_DRAGON });
	card* bandit = p0.list_mzone[0];
	check(d.chain.empty(), "the opponent's Effect Veiler (hand) was chained to");
	check(bandit && !bandit->is_status(STATUS_DISABLED), "Effect Veiler was negated: the Bandit keeps its effects");

	// the same turn: once per turn
	d.chain = { { 1, VEILER } };
	check(d.activate(POT_OF_GREED), "you activate Pot of Greed, so the opponent can chain");
	check(d.chain.empty() && !d.was_offered(0, BANDIT), "a second Effect Veiler this turn cannot be negated");
	check(bandit->is_status(STATUS_DISABLED), "and it negates the Bandit's effects until the end of the turn");
	d.end_turn();
	check(d.at == PROCESSOR_SELECT_IDLECMD && d.f->infos.turn_player == 1, "the opponent's turn");

	check(d.activate(POT_OF_GREED), "the opponent activates Pot of Greed");
	check(!d.was_offered(0, BANDIT), "a Spell activated on the field cannot be negated");

	d.chain = { { 0, BANDIT } };
	size_t hand = p1.list_hand.size();
	check(d.activate(NESSIE), "the opponent activates Danger! Nessie! in the hand");
	check(d.chain.empty(), "the Bandit negates it, in the next turn again");
	check(Duel::count(p1.list_grave, NESSIE) == 1 && p1.list_hand.size() == hand - 1 && p1.list_mzone[0] == nullptr,
		"Nessie is destroyed in the hand, nothing else happens");
	check(d.activate(BREAKTHROUGH), "the opponent activates Breakthrough Skill in the GY");
	check(!d.was_offered(0, BANDIT), "which cannot be negated the same turn");
}

static void negate_gy() {
	std::printf("-- Negate: an effect in the GY; two Bandits\n");
	for(int summoned = 0; summoned < 2; ++summoned) {
		Duel d;
		d.add(BREAKTHROUGH, 1, LOCATION_GRAVE, 0, POS_FACEUP);
		d.add(NESSIE, 1, LOCATION_HAND);
		if(summoned) {
			d.add(BANDIT, 0, LOCATION_HAND);
			d.add(CYBER_DRAGON, 0, LOCATION_HAND);
			d.add(CYBER_DRAGON, 0, LOCATION_HAND);
		} else
			d.add(BANDIT, 0, LOCATION_MZONE, 0);
		d.start();
		if(summoned) {
			d.summon(BANDIT, { CYBER_DRAGON, CYBER_DRAGON });
			// a second Bandit, as if Normal Summoned too
			d.add(BANDIT, 0, LOCATION_MZONE, 1);
			d.f->player[0].list_mzone[1]->summon_info = d.f->player[0].list_mzone[0]->summon_info;
		}
		d.end_turn();
		d.chain = { { 0, BANDIT } };
		check(d.activate(BREAKTHROUGH), "the opponent activates Breakthrough Skill in the GY");
		card* bandit = d.f->player[0].list_mzone[0];
		if(!summoned) {
			check(!d.was_offered(0, BANDIT), "a Bandit that was not Normal Summoned cannot negate it");
			check(bandit->is_status(STATUS_DISABLED), "and loses its effects");
			continue;
		}
		check(d.chain.empty() && !bandit->is_status(STATUS_DISABLED), "the Bandit negates it");
		check(d.activate(NESSIE), "the opponent activates Danger! Nessie! in the hand");
		check(!d.was_offered(0, BANDIT), "the second Bandit cannot negate the same turn");
	}
}

static void battle_phase() {
	std::printf("-- Battle Phase\n");
	{
		Duel d;
		d.add(BANDIT, 0, LOCATION_MZONE, 0);
		d.add(BANDIT, 0, LOCATION_MZONE, 1);
		d.add(MST, 0, LOCATION_HAND);
		d.add(CYBER_DRAGON, 1, LOCATION_MZONE, 0);
		d.add(FILLER, 1, LOCATION_MZONE, 1);
		d.start();
		auto& p0 = d.f->player[0];
		auto& p1 = d.f->player[1];
		check(d.effect_index(BANDIT) < 0, "not in the Main Phase");
		d.end_turn();   // no Battle Phase on the first turn of the duel
		d.chain = { { 0, BANDIT } };
		check(d.at == PROCESSOR_SELECT_IDLECMD && !d.was_offered(0, BANDIT), "not in the opponent's Main Phase");
		d.to_battle_phase();
		check(d.chain.empty(), "it can be activated in the opponent's Battle Phase");
		auto all_defense = [&] {
			return Duel::count(p1.list_mzone, CYBER_DRAGON, POS_FACEUP_DEFENSE) == 1
				&& Duel::count(p1.list_mzone, FILLER, POS_FACEUP_DEFENSE) == 1;
		};
		check(all_defense(), "all of the opponent's monsters are in Defense Position");
		check(Duel::count(p0.list_mzone, BANDIT, POS_FACEUP_ATTACK) == 2, "yours stay as they were");
		check(Duel::count(p0.list_hand, MST) == 1, "the revealed hand stays in the hand");
		// back to Attack Position by hand: is it offered a second time, by either Bandit?
		for(int i = 0; i < 2; ++i) p1.list_mzone[i]->current.position = POS_FACEUP_ATTACK;
		d.end_turn();
		check(!d.was_offered(0, BANDIT), "once per turn, also with a second Bandit");
		check(d.f->infos.turn_player == 0 && d.at == PROCESSOR_SELECT_IDLECMD, "your next turn");
		d.chain = { { 0, BANDIT } };
		d.to_battle_phase();
		if(!d.chain.empty()) { // offered as an action of the Battle Phase
			d.chain.clear();
			check(d.activate(BANDIT), "it can be activated in your Battle Phase, in the next turn again");
		}
		check(all_defense(), "the opponent's monsters are in Defense Position again");
	}
	{
		Duel d;
		d.add(BANDIT, 0, LOCATION_MZONE, 0);
		d.add(FILLER, 1, LOCATION_MZONE, 0);
		d.start();
		d.end_turn();
		d.to_battle_phase();
		check(d.f->player[0].list_hand.empty() && !d.was_offered(0, BANDIT), "with no cards in the hand there is nothing to reveal");
	}
}

int main() {
	std::setvbuf(stdout, nullptr, _IOLBF, 0);
	init_engine();
	set_message_handler(on_log);
	const card_data& cd = g_cards[BANDIT];
	check(cd.type == (TYPE_MONSTER | TYPE_EFFECT) && cd.level == 10 && cd.attack == 2500 && cd.defense == 2000
		&& cd.race == RACE_WARRIOR && cd.attribute == ATTRIBUTE_WIND, "Level 10 WIND Warrior, ATK 2500 / DEF 2000");
	tribute_summon();
	negate_in_hand_and_gy();
	negate_gy();
	battle_phase();
	check(g_errors == 0, "no script errors");
	std::printf(g_fail ? "FAILED %d\n" : "PASSED\n", g_fail);
	return g_fail ? 1 : 0;
}
