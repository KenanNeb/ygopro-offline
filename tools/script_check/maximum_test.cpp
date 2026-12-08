// Maximum Summon in a Rush Duel with real Rush cards (expansions/rush.cdb + scripts):
// "Wyrm Excavator the Heavy Cavalry Draco" with its [L] and [R] pieces.
// Checks: the center is Special Summoned in Maximum Mode, the pieces stand Left - Center - Right
// in the 3 Main Monster Zones, and the Maximum ATK applies.
// Build and run from the repository root:
//   g++ -O2 -std=c++17 -o tools/script_check/maximum_test tools/script_check/maximum_test.cpp \
//       bin/release/libocgcore.a bin/release/liblua.a -Ilua/src -lsqlite3 && tools/script_check/maximum_test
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

static constexpr uint32_t CENTER = 160004022, LEFT = 160004021, RIGHT = 160004023, MAXIMUM_ATK = 3500;
static std::unordered_map<uint32_t, card_data> g_cards;
static std::vector<uint8_t> g_buf;
static std::vector<std::string> g_errors;

static uint8_t* reader(const char* name, int* len) {
	std::string n(name);
	if(n.rfind("./script/", 0) == 0) n = n.substr(9);
	FILE* f = nullptr;
	for(const char* dir : { "expansions/script/", "script/" })
		if((f = std::fopen((dir + n).c_str(), "rb"))) break;
	if(!f) return nullptr;
	std::fseek(f, 0, SEEK_END); long sz = std::ftell(f); std::fseek(f, 0, SEEK_SET);
	g_buf.resize(sz + 1);
	*len = (int)std::fread(g_buf.data(), 1, sz, f);
	std::fclose(f);
	return g_buf.data();
}
static uint32_t mt_read_card(uint32_t code, card_data* data) {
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
		cd.level = (uint32_t)sqlite3_column_int64(st, 5) & 0xff;
		cd.race = sqlite3_column_int(st, 6);
		cd.attribute = sqlite3_column_int(st, 7);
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
			uint32_t flag = u.arg3;
			uint8_t resp[3] = { p, LOCATION_MZONE, 0 };
			for(uint8_t s = 0; s < 5; ++s)
				if(!(flag & (1u << s))) { resp[2] = s; break; }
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
		default: return u.type;
		}
	}
	return 0;
}

int main() {
	load_db("cards.cdb");
	load_db("expansions/rush.cdb");
	set_script_reader(reader);
	set_card_reader(mt_read_card);
	set_message_handler(on_message);
	intptr_t pduel = create_duel(42);
	field* f = ((duel*)pduel)->game_field;
	set_player_info(pduel, 0, 8000, 4, 1);
	set_player_info(pduel, 1, 8000, 4, 1);
	preset_duel_options(pduel, DUEL_RUSH | DUEL_PSEUDO_SHUFFLE);
	// filler first: the last cards added are drawn first
	for(int p = 0; p < 2; ++p)
		for(int i = 0; i < 30; ++i)
			new_card(pduel, 160001000 + (i % 3) * 1000, p, p, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	for(uint32_t code : { RIGHT, LEFT, CENTER })
		new_card(pduel, code, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	start_duel(pduel, (5u << 16) | DUEL_RUSH | DUEL_PSEUDO_SHUFFLE);

	uint16_t t = run(pduel);
	check(t == PROCESSOR_SELECT_IDLECMD, "player 0 is in Main Phase 1", t, PROCESSOR_SELECT_IDLECMD);
	int idx = -1;
	for(size_t i = 0; i < f->core.spsummonable_cards.size(); ++i)
		if(f->core.spsummonable_cards[i]->data.code == CENTER) idx = (int)i;
	check(idx >= 0, "the center piece can be Maximum Summoned from the hand", idx, 0);
	if(idx >= 0) {
		set_responsei(pduel, (idx << 16) | 1);
		run(pduel);
	}
	card* m[5] = {};
	for(int s = 0; s < 5; ++s) m[s] = f->player[0].list_mzone[s];
	auto code = [&](int s) { return m[s] ? (long)m[s]->data.code : 0L; };
	check(code(1) == LEFT, "[L] in the left zone", code(1), LEFT);
	check(code(2) == CENTER, "center in the middle zone", code(2), CENTER);
	check(code(3) == RIGHT, "[R] in the right zone", code(3), RIGHT);
	// Maximum ATK 3500, and [L] gives the Maximum monster 300 ATK for each card in its controller's hand
	long want_atk = MAXIMUM_ATK + 300L * query_field_count(pduel, 0, LOCATION_HAND);
	if(m[2]) check(m[2]->get_attack() == want_atk, "center: Maximum ATK + [L]'s effect", m[2]->get_attack(), want_atk);
	for(int s : { 1, 3 })
		if(m[s]) check(m[s]->is_affected_by_effect(EFFECT_CANNOT_ATTACK) != nullptr, "side piece cannot attack", 0, 0);
	for(auto& e : g_errors) std::printf("script: %s\n", e.c_str());
	check(g_errors.empty(), "no script errors", (long)g_errors.size(), 0);
	end_duel(pduel);
	std::printf(g_fail ? "FAILED %d\n" : "PASSED\n", g_fail);
	return g_fail ? 1 : 0;
}
