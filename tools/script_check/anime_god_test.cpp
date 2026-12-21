// The anime Egyptian God "Obelisk the Tormentor (Anime)" (511600398) and "Attack Guidance Armor (Anime)"
// (511002051) in a real duel. Both use EDOPro functions that the duel tests (tools/tests/duel_ai_test.cpp,
// story_duel_test.cpp) found broken in our engine; tools/edopro_compat/shims.lua fills them in:
//   - aux.AddNormalSummonProcedure picks the Tributes in a target that our engine never calls: Obelisk
//     "Requires 3 Tributes" and could not be Normal Summoned with them
//   - Card.CanAttack did not exist: Obelisk's Battle Phase effect raised an error whenever it was checked
//   - Duel.HintSelection(card): ours only takes a Group
//   - Duel.ChangeAttackTarget onto the attacker's own monster (EFFECT_SELF_ATTACK): our engine refuses it
// The duel:
//   turn 1 (player 0): Tribute Summon Obelisk (Anime) with 3 "Yaiba Robo"; 2 "Vorse Raider" stay
//   turn 2 (player 1): "Vorse Raider" attacks Obelisk; player 0 activates Attack Guidance Armor (Anime) and
//                      moves the attack onto player 1's own "Yaiba Robo" -> it is destroyed, player 1 takes 900
//   turn 3 (player 0): in the Battle Phase, Obelisk's effect is offered; Tribute the 2 "Vorse Raider",
//                      destroy player 1's Attack Position monsters and attack directly for 4000
// Build and run from the repository root:
//   g++ -O2 -std=c++17 -o tools/script_check/anime_god_test tools/script_check/anime_god_test.cpp \
//       bin/release/libocgcore.a bin/release/liblua.a -Ilua/src -lsqlite3 && tools/script_check/anime_god_test
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>
#include <unordered_map>
#include <sqlite3.h>
#include "../../ocgcore/ocgapi.h"
#include "../../ocgcore/duel.h"
#include "../../ocgcore/field.h"
#include "../../ocgcore/card.h"
#include "../../ocgcore/effect.h"

static constexpr uint32_t OBELISK = 511600398, ARMOR = 511002051;
static constexpr uint32_t YAIBA = 10315429;  // Yaiba Robo, Normal, Level 4, 1000 ATK
static constexpr uint32_t RAIDER = 14898066; // Vorse Raider, Normal, Level 4, 1900 ATK
static constexpr uint32_t FILLER = 89631139; // Blue-Eyes White Dragon (Level 8, cannot be Normal Summoned here)
static constexpr uint32_t CARD_ARTWORK_VERSIONS_OFFSET = 20; // same as gframe/data_manager.cpp
static std::unordered_map<uint32_t, card_data> g_cards;
static std::vector<uint8_t> g_buf;
static std::vector<std::string> g_errors;

static uint8_t* reader(const char* name, int* len) {
	std::string n(name);
	if(n.rfind("./script/", 0) == 0) n = n.substr(9);
	FILE* f = nullptr;
	for(const char* dir : { "script/", "expansions/script/" }) // the game's order
		if((f = std::fopen((dir + n).c_str(), "rb"))) break;
	if(!f) return nullptr;
	std::fseek(f, 0, SEEK_END); long sz = std::ftell(f); std::fseek(f, 0, SEEK_SET);
	g_buf.resize(sz + 1);
	*len = (int)std::fread(g_buf.data(), 1, sz, f);
	std::fclose(f);
	return g_buf.data();
}
static uint32_t test_read_card(uint32_t code, card_data* data) {
	auto it = g_cards.find(code);
	if(it == g_cards.end()) { data->clear(); return 0; }
	*data = it->second;
	return 0;
}
static uint32_t on_message(intptr_t pduel, uint32_t) {
	char buf[1024];
	get_log_message(pduel, buf);
	g_errors.push_back(buf);
	return 0;
}
static void load_db(const char* path) {
	sqlite3* db;
	if(sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nullptr) != SQLITE_OK) return;
	sqlite3_stmt* st;
	sqlite3_prepare_v2(db, "SELECT id,alias,type,atk,def,level,race,attribute FROM datas", -1, &st, nullptr);
	while(sqlite3_step(st) == SQLITE_ROW) {
		card_data cd;
		cd.code = sqlite3_column_int(st, 0);
		cd.alias = sqlite3_column_int(st, 1);
		cd.type = sqlite3_column_int(st, 2);
		cd.attack = sqlite3_column_int(st, 3);
		cd.defense = sqlite3_column_int(st, 4);
		uint32_t level = (uint32_t)sqlite3_column_int64(st, 5);
		cd.level = level & 0xff;
		cd.race = sqlite3_column_int(st, 6);
		cd.attribute = sqlite3_column_int(st, 7);
		// same rule as the game: an alias that is not an alternative artwork is the card's duel name
		if(cd.alias && !(cd.type & TYPE_TOKEN) &&
		    !(cd.alias < cd.code + CARD_ARTWORK_VERSIONS_OFFSET && cd.code < cd.alias + CARD_ARTWORK_VERSIONS_OFFSET)) {
			cd.rule_code = cd.alias;
			cd.alias = 0;
		}
		g_cards[cd.code] = cd;
	}
	sqlite3_finalize(st);
	sqlite3_close(db);
}

static int g_fail = 0;
static void check(bool ok, const char* what, long got, long want) {
	std::printf("%s %s (got %ld, want %ld)\n", ok ? "ok  " : "FAIL", what, got, want);
	if(!ok) ++g_fail;
}

static uint32_t g_chain_code = 0; // activate the effect of this card when a chain is offered
static bool g_offered = false;    // ... and remember that it was offered
// Runs the duel until a player has to give an idle or battle command or choose cards; answers the rest.
static uint16_t run(intptr_t pduel) {
	field* f = ((duel*)pduel)->game_field;
	uint8_t msg[0x20000];
	for(int guard = 0; guard < 500; ++guard) {
		uint32_t r = process(pduel);
		get_message(pduel, msg);
		if(r & PROCESSOR_END) return 0;
		if(!(r & PROCESSOR_WAITING)) continue;
		if(f->core.units.empty()) return 0;
		auto& u = *f->core.units.begin();
		switch(u.type) {
		case PROCESSOR_SELECT_PLACE: {
			uint8_t p = (uint8_t)u.arg1;
			uint32_t flag = (uint32_t)u.arg2;
			uint8_t resp[3] = { p, LOCATION_MZONE, 0 };
			for(uint8_t s = 0; s < 7; ++s)
				if(!(flag & (1u << s))) { resp[2] = s; break; }
			set_responseb(pduel, resp);
			break;
		}
		case PROCESSOR_SELECT_POSITION: set_responsei(pduel, POS_FACEUP_ATTACK); break;
		case PROCESSOR_SELECT_CHAIN: {
			int idx = -1;
			for(size_t i = 0; i < f->core.select_chains.size(); ++i)
				if(g_chain_code && f->core.select_chains[i].triggering_effect->get_handler()->data.code == g_chain_code) {
					g_offered = true;
					idx = (int)i;
				}
			set_responsei(pduel, idx);
			break;
		}
		case PROCESSOR_SELECT_EFFECTYN:
		case PROCESSOR_SELECT_YESNO:
		case PROCESSOR_SELECT_OPTION: set_responsei(pduel, 0); break;
		default:
			if(u.type < PROCESSOR_SELECT_IDLECMD || (u.type > PROCESSOR_SELECT_TRIBUTE && u.type < PROCESSOR_ANNOUNCE_RACE))
				continue;
			return u.type;
		}
	}
	return 0;
}
static int index_of(const card_vector& list, uint32_t code, uint8_t controler = 2) {
	for(size_t i = 0; i < list.size(); ++i)
		if(list[i]->data.code == code && (controler > 1 || list[i]->current.controler == controler)) return (int)i;
	return -1;
}
static card* on_field(field* f, uint8_t p, uint32_t code) {
	for(card* c : f->player[p].list_mzone)
		if(c && c->data.code == code) return c;
	return nullptr;
}
static int count_in(const card_vector& list, uint32_t code) {
	int n = 0;
	for(card* c : list)
		if(c && c->data.code == code) ++n;
	return n;
}
// answers a card selection (tribute, release, target) with every listed card of `code`, up to `max`
static void pick(intptr_t pduel, uint32_t code, int max, uint8_t controler = 2) {
	field* f = ((duel*)pduel)->game_field;
	uint8_t resp[16] = { 0 };
	for(size_t i = 0; i < f->core.select_cards.size() && resp[0] < max; ++i) {
		card* c = f->core.select_cards[i];
		if(c->data.code == code && (controler > 1 || c->current.controler == controler))
			resp[1 + resp[0]++] = (uint8_t)i;
	}
	set_responseb(pduel, resp);
}

int main() {
	load_db("cards.cdb");
	load_db("expansions/anime.cdb");
	set_script_reader(reader);
	set_card_reader(test_read_card);
	set_message_handler(on_message);

	intptr_t pduel = create_duel(7);
	field* f = ((duel*)pduel)->game_field;
	set_player_info(pduel, 0, 8000, 5, 1);
	set_player_info(pduel, 1, 8000, 5, 1);
	for(int i = 0; i < 30; ++i) new_card(pduel, FILLER, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	for(int i = 0; i < 30; ++i) new_card(pduel, FILLER, 1, 1, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	for(uint32_t s = 0; s < 3; ++s) new_card(pduel, YAIBA, 0, 0, LOCATION_MZONE, s, POS_FACEUP_ATTACK);
	for(uint32_t s = 3; s < 5; ++s) new_card(pduel, RAIDER, 0, 0, LOCATION_MZONE, s, POS_FACEUP_DEFENSE);
	new_card(pduel, OBELISK, 0, 0, LOCATION_HAND, 0, POS_FACEDOWN_DEFENSE);
	new_card(pduel, ARMOR, 0, 0, LOCATION_SZONE, 0, POS_FACEDOWN);
	new_card(pduel, YAIBA, 1, 1, LOCATION_MZONE, 0, POS_FACEUP_ATTACK);
	new_card(pduel, RAIDER, 1, 1, LOCATION_HAND, 0, POS_FACEDOWN_DEFENSE);
	start_duel(pduel, (4u << 16) | DUEL_PSEUDO_SHUFFLE); // Master Rule 4

	// turn 1, player 0: Tribute Summon Obelisk with the 3 Yaiba Robo
	uint16_t t = run(pduel);
	check(t == PROCESSOR_SELECT_IDLECMD && f->infos.turn_player == 0, "turn 1: player 0 is in Main Phase 1", t, PROCESSOR_SELECT_IDLECMD);
	int idx = index_of(f->core.summonable_cards, OBELISK);
	check(idx >= 0, "Obelisk the Tormentor (Anime) can be Normal Summoned", idx, 0);
	if(idx < 0) return 1;
	set_responsei(pduel, (idx << 16) | 0);
	t = run(pduel);
	check(t == PROCESSOR_SELECT_TRIBUTE || t == PROCESSOR_SELECT_TRIBUTE_P, "player 0 chooses the Tributes", t, PROCESSOR_SELECT_TRIBUTE);
	pick(pduel, YAIBA, 3);
	t = run(pduel);
	card* obelisk = on_field(f, 0, OBELISK);
	check(obelisk != nullptr, "Obelisk is on the field", obelisk != nullptr, 1);
	check(count_in(f->player[0].list_grave, YAIBA) == 3, "the 3 Yaiba Robo were Tributed", count_in(f->player[0].list_grave, YAIBA), 3);
	if(!obelisk) {
		for(auto& e : g_errors) std::printf("script: %s\n", e.c_str());
		return 1;
	}
	check(obelisk->get_attack() == 4000, "Obelisk has 4000 ATK", obelisk->get_attack(), 4000);
	set_responsei(pduel, 7); // End Phase

	// turn 2, player 1: Vorse Raider attacks Obelisk; Attack Guidance Armor moves the attack
	t = run(pduel);
	check(t == PROCESSOR_SELECT_IDLECMD && f->infos.turn_player == 1, "turn 2: player 1 is in Main Phase 1", t, PROCESSOR_SELECT_IDLECMD);
	idx = index_of(f->core.summonable_cards, RAIDER);
	set_responsei(pduel, (idx << 16) | 0);
	t = run(pduel);
	set_responsei(pduel, 6); // Battle Phase
	t = run(pduel);
	check(t == PROCESSOR_SELECT_BATTLECMD, "player 1 is in the Battle Phase", t, PROCESSOR_SELECT_BATTLECMD);
	idx = index_of(f->core.attackable_cards, RAIDER);
	set_responsei(pduel, (idx << 16) | 1);
	t = run(pduel);
	check(t == PROCESSOR_SELECT_CARD, "Vorse Raider chooses an attack target", t, PROCESSOR_SELECT_CARD);
	g_chain_code = ARMOR;
	pick(pduel, OBELISK, 1);
	t = run(pduel);
	check(g_offered, "Attack Guidance Armor (Anime) can be activated", g_offered, 1);
	check(t == PROCESSOR_SELECT_CARD, "player 0 chooses the new attack target", t, PROCESSOR_SELECT_CARD);
	g_chain_code = 0;
	pick(pduel, YAIBA, 1, 1);
	t = run(pduel);
	check(on_field(f, 1, YAIBA) == nullptr && count_in(f->player[1].list_grave, YAIBA) == 1,
	      "Vorse Raider battled player 1's own Yaiba Robo and destroyed it", count_in(f->player[1].list_grave, YAIBA), 1);
	check(f->player[1].lp == 7100, "player 1 took 900 battle damage", f->player[1].lp, 7100);
	check(on_field(f, 0, OBELISK) != nullptr && f->player[0].lp == 8000, "Obelisk and player 0's LP are untouched", f->player[0].lp, 8000);
	if(t == PROCESSOR_SELECT_BATTLECMD)
		set_responsei(pduel, 3); // End Phase
	else
		set_responsei(pduel, 7);

	// turn 3, player 0: Obelisk's Battle Phase effect
	t = run(pduel);
	check(t == PROCESSOR_SELECT_IDLECMD && f->infos.turn_player == 0, "turn 3: player 0 is in Main Phase 1", t, PROCESSOR_SELECT_IDLECMD);
	set_responsei(pduel, 6); // Battle Phase
	t = run(pduel);
	check(t == PROCESSOR_SELECT_BATTLECMD, "player 0 is in the Battle Phase", t, PROCESSOR_SELECT_BATTLECMD);
	check(index_of(f->core.attackable_cards, OBELISK) >= 0, "Obelisk can attack", index_of(f->core.attackable_cards, OBELISK), 0);
	int chain = -1;
	for(size_t i = 0; i < f->core.select_chains.size(); ++i)
		if(f->core.select_chains[i].triggering_effect->get_handler()->data.code == OBELISK)
			chain = (int)i;
	check(chain >= 0, "Obelisk's effect is offered (it can attack and 2 other monsters can be Tributed)", chain, 0);
	if(chain >= 0) {
		set_responsei(pduel, (chain << 16) | 0);
		t = run(pduel);
		if(t == PROCESSOR_SELECT_RELEASE || t == PROCESSOR_SELECT_CARD || t == PROCESSOR_SELECT_TRIBUTE) {
			pick(pduel, RAIDER, 2, 0);
			t = run(pduel);
		}
		// the Tributes for the cost are chosen one by one
		for(int n = 0; n < 4 && t == PROCESSOR_SELECT_UNSELECT_CARD; ++n) {
			idx = index_of(f->core.select_cards, RAIDER, 0);
			uint8_t buf[2] = { 1, (uint8_t)idx };
			if(idx < 0) {
				set_responsei(pduel, -1);
			} else
				set_responseb(pduel, buf);
			t = run(pduel);
		}
		check(count_in(f->player[0].list_grave, RAIDER) == 2, "the 2 Vorse Raider were Tributed", count_in(f->player[0].list_grave, RAIDER), 2);
		check(count_in(f->player[1].list_grave, RAIDER) == 1, "player 1's Vorse Raider was destroyed", count_in(f->player[1].list_grave, RAIDER), 1);
		check(f->player[1].lp == 3100, "Obelisk attacked directly for 4000", f->player[1].lp, 3100);
	}

	for(auto& e : g_errors) std::printf("script: %s\n", e.c_str());
	check(g_errors.empty(), "no script errors", (long)g_errors.size(), 0);
	end_duel(pduel);
	std::printf(g_fail ? "FAILED %d\n" : "PASSED\n", g_fail);
	return g_fail ? 1 : 0;
}
