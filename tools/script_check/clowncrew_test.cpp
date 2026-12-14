// The official "Clown Crew" cards (expansions/anime.cdb + their Project Ignis scripts) in a real duel.
// Checks:
//   - "Clown Crew Flair": reveal it in the hand, add 1 non-Ritual "Clown Crew" card from the Deck, then discard 1
//   - "Clown Crew Malabarisme": Special Summon a "Clown Crew" monster from the Extra Deck, ignoring its
//     Summoning conditions
// Build and run from the repository root:
//   g++ -O2 -std=c++17 -o tools/script_check/clowncrew_test tools/script_check/clowncrew_test.cpp \
//       bin/release/libocgcore.a bin/release/liblua.a -Ilua/src -lsqlite3 && tools/script_check/clowncrew_test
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

static constexpr uint32_t FLAIR = 42759961, MALABARISME = 83232904, REHEARSAL = 20448151;
static constexpr uint32_t FIENDS = 91237821, METEOR = 93172951;
static constexpr uint32_t FILLER = 89631139; // Blue-Eyes White Dragon
static constexpr uint32_t SET_CLOWN_CREW = 0x1d3;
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
static uint32_t cc_read_card(uint32_t code, card_data* data) {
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
// later databases replace earlier rows with the same id, as in gframe/data_manager.cpp
static void load_db(const char* path) {
	sqlite3* db;
	if(sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nullptr) != SQLITE_OK) return;
	sqlite3_stmt* st;
	sqlite3_prepare_v2(db, "SELECT id,alias,setcode,type,atk,def,level,race,attribute FROM datas", -1, &st, nullptr);
	while(sqlite3_step(st) == SQLITE_ROW) {
		card_data cd;
		cd.code = sqlite3_column_int(st, 0);
		cd.alias = sqlite3_column_int(st, 1);
		if(sqlite3_column_type(st, 2) == SQLITE_BLOB) { // TDOANE: little-endian uint16 list
			int count = sqlite3_column_bytes(st, 2) / 2;
			auto* b = static_cast<const unsigned char*>(sqlite3_column_blob(st, 2));
			for(int i = 0; i < count && i < SIZE_SETCODE; ++i)
				cd.setcode[i] = (uint16_t)(b[2 * i] | (b[2 * i + 1] << 8));
		} else
			write_setcode(cd.setcode, (uint64_t)sqlite3_column_int64(st, 2));
		cd.type = sqlite3_column_int(st, 3);
		cd.attack = sqlite3_column_int(st, 4);
		cd.defense = sqlite3_column_int(st, 5);
		if(cd.type & TYPE_LINK) {
			cd.link_marker = cd.defense;
			cd.defense = 0;
		}
		uint32_t level = (uint32_t)sqlite3_column_int64(st, 6);
		cd.level = level & 0xff;
		cd.lscale = (level >> 24) & 0xff;
		cd.rscale = (level >> 16) & 0xff;
		cd.race = sqlite3_column_int(st, 7);
		cd.attribute = sqlite3_column_int(st, 8);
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

// Answers every choice except the idle command with the first possible answer.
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
			// flag: a set bit is a zone that cannot be chosen; bits 0-6 Monster Zones, 8-12 Spell & Trap Zones
			uint8_t resp[3] = { p, LOCATION_MZONE, 0 };
			bool found = false;
			for(uint8_t s = 0; s < 7 && !found; ++s)
				if(!(flag & (1u << s))) { resp[2] = s; found = true; }
			for(uint8_t s = 0; s < 5 && !found; ++s)
				if(!(flag & (1u << (s + 8)))) { resp[1] = LOCATION_SZONE; resp[2] = s; found = true; }
			set_responseb(pduel, resp);
			break;
		}
		case PROCESSOR_SELECT_UNSELECT_CARD:
			if(!f->core.select_cards.empty()) {
				uint8_t resp[2] = { 1, 0 };
				set_responseb(pduel, resp);
			} else
				set_responsei(pduel, -1);
			break;
		case PROCESSOR_SELECT_CARD: {
			uint8_t min = (uint8_t)(u.arg2 & 0xff);
			if(!min) min = 1;
			uint8_t resp[64] = { min };
			for(uint8_t i = 0; i < min; ++i) resp[i + 1] = i;
			set_responseb(pduel, resp);
			break;
		}
		case PROCESSOR_SELECT_POSITION: set_responsei(pduel, POS_FACEUP_ATTACK); break;
		case PROCESSOR_SELECT_CHAIN: set_responsei(pduel, -1); break;
		case PROCESSOR_SELECT_YESNO:
		case PROCESSOR_SELECT_EFFECTYN:
		case PROCESSOR_SELECT_OPTION: set_responsei(pduel, 0); break;
		default:
			// a pause for the client (PROCESSOR_WAIT, e.g. after Duel.ConfirmCards) needs no answer
			if(u.type < PROCESSOR_SELECT_IDLECMD || (u.type > PROCESSOR_SELECT_TRIBUTE && u.type < PROCESSOR_ANNOUNCE_RACE))
				continue;
			return u.type;
		}
	}
	return 0;
}

static int count(const card_vector& list, uint32_t code) {
	int n = 0;
	for(auto* c : list)
		if(c->data.code == code) ++n;
	return n;
}
static int chain_index(field* f, uint32_t code) {
	for(size_t i = 0; i < f->core.select_chains.size(); ++i)
		if(f->core.select_chains[i].triggering_effect->get_handler()->data.code == code) return (int)i;
	return -1;
}

int main() {
	load_db("cards.cdb");
	load_db("expansions/anime.cdb");
	set_script_reader(reader);
	set_card_reader(cc_read_card);
	set_message_handler(on_message);
	intptr_t pduel = create_duel(7);
	field* f = ((duel*)pduel)->game_field;
	set_player_info(pduel, 0, 8000, 5, 1);
	set_player_info(pduel, 1, 8000, 5, 1);
	// first cards added are at the bottom of the Deck; the last ones are drawn first
	for(int i = 0; i < 2; ++i) new_card(pduel, REHEARSAL, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	for(int i = 0; i < 30; ++i) new_card(pduel, FILLER, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	for(int i = 0; i < 35; ++i) new_card(pduel, FILLER, 1, 1, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	for(uint32_t code : { FIENDS, METEOR }) new_card(pduel, code, 0, 0, LOCATION_EXTRA, 0, POS_FACEDOWN_DEFENSE);
	for(uint32_t code : { FLAIR, MALABARISME }) new_card(pduel, code, 0, 0, LOCATION_HAND, 0, POS_FACEDOWN_DEFENSE);
	start_duel(pduel, (4u << 16) | DUEL_PSEUDO_SHUFFLE); // Master Rule 4

	uint16_t t = run(pduel);
	check(t == PROCESSOR_SELECT_IDLECMD, "player 0 is in Main Phase 1", t, PROCESSOR_SELECT_IDLECMD);
	check(g_cards[FLAIR].is_setcode(SET_CLOWN_CREW), "Flair is a \"Clown Crew\" card", 0, 0);

	// Flair: reveal it; add 1 "Clown Crew" card from the Deck (only "Clown Crew Rehearsal" there), then discard 1
	auto& p0 = f->player[0];
	size_t hand = p0.list_hand.size();
	int idx = chain_index(f, FLAIR);
	check(idx >= 0, "Flair's effect can be activated from the hand", idx, 0);
	if(idx >= 0) {
		set_responsei(pduel, (idx << 16) | 5);
		t = run(pduel);
	}
	check(count(p0.list_main, REHEARSAL) == 1, "Rehearsal left the Deck", count(p0.list_main, REHEARSAL), 1);
	check(p0.list_grave.size() == 1, "1 card was discarded", (long)p0.list_grave.size(), 1);
	check(p0.list_hand.size() == hand, "hand: +1 added, -1 discarded", (long)p0.list_hand.size(), (long)hand);
	long rehearsal_seen = count(p0.list_hand, REHEARSAL) + count(p0.list_grave, REHEARSAL);
	check(rehearsal_seen == 1, "Rehearsal went to the hand", rehearsal_seen, 1);

	// Malabarisme: Special Summon "Clown Crew" monsters from the Extra Deck, ignoring their Summoning conditions
	check(count(p0.list_hand, MALABARISME) == 1, "Malabarisme is still in the hand", count(p0.list_hand, MALABARISME), 1);
	idx = chain_index(f, MALABARISME);
	check(idx >= 0, "Malabarisme can be activated", idx, 0);
	if(idx >= 0) {
		set_responsei(pduel, (idx << 16) | 5);
		t = run(pduel);
	}
	long summoned = 0;
	for(card* c : p0.list_mzone)
		if(c && (c->data.code == FIENDS || c->data.code == METEOR)) ++summoned;
	check(summoned >= 1, "a \"Clown Crew\" Extra Deck monster is on the field", summoned, 1);

	for(auto& e : g_errors) std::printf("script: %s\n", e.c_str());
	check(g_errors.empty(), "no script errors", (long)g_errors.size(), 0);
	end_duel(pduel);
	std::printf(g_fail ? "FAILED %d\n" : "PASSED\n", g_fail);
	return g_fail ? 1 : 0;
}
