// The words on the buttons and questions of the anime and Rush cards.
//
// A card script names a prompt text as aux.Stringid(card code, n); the engine passes the number on in 32
// bits and the clients (gframe/data_manager.cpp GetDesc, xr/src/promptui.js describeText) read it back as
// code * 16 + n. EDOPro's scripts used to count another way, and their buttons showed "???".
//   1. Every card of expansions/anime.cdb, expansions/rush.cdb and expansions/konami.cdb is loaded, and the
//      text of each of its effects is looked up the way the clients do. None may point at nothing; an effect whose text is
//      empty in the database counts as "name only" (the clients show the card's name and a number).
//   2. Enemy Controller (Anime) is played in a duel: its 8 buttons have to be the arrows and letters.
// Build and run from the repository root:
//   g++ -O2 -std=c++17 -o tools/script_check/prompt_text_test tools/script_check/prompt_text_test.cpp \
//       bin/release/libocgcore.a bin/release/liblua.a -Ilua/src -lsqlite3 && tools/script_check/prompt_text_test
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <set>
#include <string>
#include <vector>
#include <unordered_map>
#include <sqlite3.h>
#include "../../ocgcore/ocgapi.h"
#include "../../ocgcore/duel.h"
#include "../../ocgcore/field.h"
#include "../../ocgcore/card.h"
#include "../../ocgcore/effect.h"

static constexpr uint32_t ENEMY_CONTROLLER = 511000604;
static constexpr uint32_t FILLER = 89631139; // Blue-Eyes White Dragon
static constexpr uint32_t CARD_ARTWORK_VERSIONS_OFFSET = 20; // same as gframe/data_manager.cpp

struct Texts { std::string name; std::string line[16]; };
static std::unordered_map<uint32_t, card_data> g_cards;
static std::unordered_map<uint32_t, Texts> g_texts;
static std::unordered_map<uint32_t, uint32_t> g_wide; // low 28 bits -> card code
static std::unordered_map<uint32_t, std::string> g_system;
static std::vector<uint8_t> g_buf;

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
	char buf[65536];
	get_log_message(pduel, buf);
	std::printf("script: %s\n", buf);
	return 0;
}
static std::vector<uint32_t> load_db(const char* path) {
	std::vector<uint32_t> codes;
	sqlite3* db;
	if(sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nullptr) != SQLITE_OK) return codes;
	sqlite3_stmt* st;
	sqlite3_prepare_v2(db, "SELECT d.id,d.alias,d.type,d.atk,d.def,d.level,d.race,d.attribute,t.* FROM datas d "
	                       "JOIN texts t ON t.id = d.id", -1, &st, nullptr); // t.*: id, name, desc, str1..str16
	while(sqlite3_step(st) == SQLITE_ROW) {
		card_data cd;
		cd.code = (uint32_t)sqlite3_column_int64(st, 0);
		cd.alias = sqlite3_column_int(st, 1);
		cd.type = sqlite3_column_int(st, 2);
		cd.attack = sqlite3_column_int(st, 3);
		cd.defense = sqlite3_column_int(st, 4);
		if(cd.type & TYPE_LINK) { cd.link_marker = cd.defense; cd.defense = 0; }
		uint32_t level = (uint32_t)sqlite3_column_int64(st, 5);
		cd.level = level & 0xff; cd.lscale = (level >> 24) & 0xff; cd.rscale = (level >> 16) & 0xff;
		cd.race = sqlite3_column_int(st, 6);
		cd.attribute = sqlite3_column_int(st, 7);
		auto text = [&](int col) { auto s = (const char*)sqlite3_column_text(st, col); return std::string(s ? s : ""); };
		Texts& t = g_texts[cd.code];
		t.name = text(9);
		for(int i = 0; i < 16; ++i) t.line[i] = text(11 + i);
		if(cd.code > 0x0fffffff) g_wide[cd.code & 0x0fffffff] = cd.code;
		// same rule as the game: an alias that is not an alternative artwork is the card's duel name
		bool artwork = cd.alias < cd.code + CARD_ARTWORK_VERSIONS_OFFSET && cd.code < cd.alias + CARD_ARTWORK_VERSIONS_OFFSET;
		if(t.name.size() > 12 && t.name.compare(t.name.size() - 12, 12, "(Pre-Errata)") == 0) artwork = false;
		if(cd.alias && !(cd.type & TYPE_TOKEN) && !artwork) { cd.rule_code = cd.alias; cd.alias = 0; }
		g_cards[cd.code] = cd;
		if(!(cd.type & TYPE_TOKEN)) codes.push_back(cd.code);
	}
	sqlite3_finalize(st);
	sqlite3_close(db);
	return codes;
}
static void load_strings(const char* path) {
	FILE* f = std::fopen(path, "r");
	if(!f) return;
	char line[1024], text[900];
	unsigned id;
	while(std::fgets(line, sizeof line, f))
		if(std::sscanf(line, "!system %u %899[^\n]", &id, text) == 2) g_system[id] = text;
	std::fclose(f);
}

enum Found { TEXT, NAME_ONLY, NOTHING };
// gframe/data_manager.cpp GetDesc
static Found look_up(uint32_t desc, std::string* out = nullptr) {
	if(desc <= 0xfff) {
		auto it = g_system.find(desc);
		if(it == g_system.end()) return NOTHING;
		if(out) *out = it->second;
		return TEXT;
	}
	uint32_t code = desc >> 4;
	auto it = g_texts.find(code);
	if(it == g_texts.end() || it->second.line[desc & 0xf].empty()) {
		auto w = g_wide.find(code);
		if(w != g_wide.end() && (it == g_texts.end() || !g_texts[w->second].line[desc & 0xf].empty()))
			it = g_texts.find(w->second);
	}
	if(it == g_texts.end()) return NOTHING;
	const std::string& s = it->second.line[desc & 0xf];
	if(out) *out = s.empty() ? it->second.name : s;
	return s.empty() ? NAME_ONLY : TEXT;
}

static int g_fail = 0;
static void check(bool ok, const char* what, const std::string& got, const std::string& want) {
	std::printf("%s %s (got %s, want %s)\n", ok ? "ok  " : "FAIL", what, got.c_str(), want.c_str());
	if(!ok) ++g_fail;
}

static int sweep(const char* name, const std::vector<uint32_t>& codes, bool rush) {
	static constexpr size_t BATCH = 200; // cards per duel: starting a duel (it reads the libraries) is the slow part
	int effects[3] = {}, cards[3] = {}, shown = 0;
	for(size_t from = 0; from < codes.size(); from += BATCH) {
		intptr_t pduel = create_duel((uint32_t)from + 1);
		set_player_info(pduel, 0, 8000, 5, 1);
		set_player_info(pduel, 1, 8000, 5, 1);
		if(rush) preset_duel_options(pduel, DUEL_RUSH);
		std::set<uint32_t> batch;
		for(size_t i = from; i < codes.size() && i < from + BATCH; ++i) {
			new_card(pduel, codes[i], 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
			batch.insert(codes[i]);
		}
		std::map<uint32_t, std::set<uint32_t>> descs; // card -> the numbers of its effects' texts
		for(effect* e : ((duel*)pduel)->effects)
			if(e->description && e->handler && batch.count(e->handler->data.code))
				descs[e->handler->data.code].insert(e->description);
		for(auto& entry : descs) {
			bool seen[3] = {};
			for(uint32_t d : entry.second) {
				Found f = look_up(d);
				++effects[f];
				seen[f] = true;
				if(f == NOTHING && shown++ < 20)
					std::printf("  %u %s: text %u is nowhere\n", entry.first, g_texts[entry.first].name.c_str(), d);
			}
			for(int i = 0; i < 3; ++i) cards[i] += seen[i];
		}
		end_duel(pduel);
	}
	std::printf("%s: %zu cards. Effect texts with words: %d (%d cards), card name only: %d (%d cards), \"\?\?\?\": %d (%d cards)\n",
	            name, codes.size(), effects[TEXT], cards[TEXT], effects[NAME_ONLY], cards[NAME_ONLY], effects[NOTHING], cards[NOTHING]);
	return effects[NOTHING];
}

static void enemy_controller() {
	intptr_t pduel = create_duel(7);
	field* f = ((duel*)pduel)->game_field;
	set_player_info(pduel, 0, 8000, 5, 1);
	set_player_info(pduel, 1, 8000, 5, 1);
	for(int p = 0; p < 2; ++p)
		for(int i = 0; i < 30; ++i) new_card(pduel, FILLER, p, p, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	new_card(pduel, ENEMY_CONTROLLER, 0, 0, LOCATION_HAND, 0, POS_FACEDOWN_DEFENSE);
	new_card(pduel, FILLER, 1, 1, LOCATION_MZONE, 2, POS_FACEUP_ATTACK);
	start_duel(pduel, (5u << 16) | DUEL_PSEUDO_SHUFFLE);
	std::vector<uint8_t> msg(0x20000);
	std::vector<std::string> buttons;
	for(int guard = 0; guard < 500 && buttons.empty(); ++guard) {
		uint32_t r = process(pduel);
		get_message(pduel, msg.data());
		if(r & PROCESSOR_END) break;
		if(!(r & PROCESSOR_WAITING) || f->core.units.empty()) continue;
		auto& u = *f->core.units.begin();
		switch(u.type) {
		case PROCESSOR_SELECT_IDLECMD: {
			int at = -1;
			for(size_t i = 0; i < f->core.select_chains.size(); ++i)
				if(f->core.select_chains[i].triggering_effect->get_handler()->data.code == ENEMY_CONTROLLER) at = (int)i;
			if(at < 0) { guard = 500; break; }
			set_responsei(pduel, (at << 16) | 5);
			break;
		}
		case PROCESSOR_SELECT_PLACE: {
			uint8_t resp[3] = { 0, LOCATION_SZONE, 2 };
			set_responseb(pduel, resp);
			break;
		}
		case PROCESSOR_SELECT_CARD: {
			uint8_t resp[2] = { 1, 0 };
			set_responseb(pduel, resp);
			break;
		}
		case PROCESSOR_SELECT_CHAIN: set_responsei(pduel, -1); break;
		case PROCESSOR_SELECT_OPTION:
			for(auto d : f->core.select_options) {
				std::string text;
				buttons.push_back(look_up((uint32_t)d, &text) == TEXT ? text : "???");
			}
			break;
		default: break;
		}
	}
	const char* want[8] = { "↑", "←", "↓", "→", "A", "B", "C", "Start" };
	check(buttons.size() == 8, "Enemy Controller (Anime) shows its buttons", std::to_string(buttons.size()), "8");
	for(size_t i = 0; i < 8 && i < buttons.size(); ++i)
		check(buttons[i] == want[i], "a button of Enemy Controller (Anime)", buttons[i], want[i]);
	end_duel(pduel);
}

int main() {
	load_strings("strings.conf");
	auto official = load_db("cards.cdb");
	auto anime = load_db("expansions/anime.cdb");
	auto rush = load_db("expansions/rush.cdb");
	auto konami = load_db("expansions/konami.cdb");
	set_script_reader(reader);
	set_card_reader(test_read_card);
	set_message_handler(on_message);
	sweep("official cards (for comparison)", official, false);
	int lost = sweep("anime cards", anime, false);
	lost += sweep("Rush cards", rush, true);
	lost += sweep("newly printed cards", konami, false);
	check(lost == 0, "every effect text of an anime, Rush or newly printed card is found", std::to_string(lost), "0");
	enemy_controller();
	std::printf(g_fail ? "FAILED %d\n" : "PASSED\n", g_fail);
	return g_fail ? 1 : 0;
}
