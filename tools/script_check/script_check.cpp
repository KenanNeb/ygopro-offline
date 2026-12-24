// Loads every card in a cards.cdb into ocgcore and reports Lua script errors.
// Usage: script_check [--rush] [--data <other.cdb>]... <cards.cdb> <script_dir> [more script dirs searched in order]
// --rush: cards load in a Rush Duel (DUEL_RUSH), as Rush card scripts expect
// --data: more card data the engine can read (as in the game, which loads every database), but
//         whose cards are not checked; e.g. an anime card that is an alternative artwork of a
//         card in cards.cdb runs that card's script
#include <cstdio>
#include <cctype>
#include <cstring>
#include <string>
#include <vector>
#include <unordered_map>
#include <sqlite3.h>
#include "../../ocgcore/ocgapi.h"
#include "../../ocgcore/card_data.h"
#include "../../ocgcore/common.h"

static constexpr uint32_t CARD_ARTWORK_VERSIONS_OFFSET = 20; // same as gframe/data_manager.cpp
// A Pre-Errata card (the card as first printed) has an alias within the artwork range but is not an
// artwork: it keeps its own script, and its alias is its duel name (gframe/data_manager.cpp is_pre_errata).
static bool is_pre_errata(const unsigned char* name) {
	static const char tag[] = "(pre-errata)";
	const size_t tag_len = sizeof(tag) - 1;
	if(!name)
		return false;
	const size_t len = std::strlen((const char*)name);
	if(len < tag_len)
		return false;
	for(size_t i = 0; i < tag_len; ++i)
		if(std::tolower(name[len - tag_len + i]) != tag[i])
			return false;
	return true;
}
static std::unordered_map<uint32_t, card_data> g_cards;
static std::vector<std::string> g_script_dirs;
static std::vector<uint8_t> g_buf;
static std::vector<std::string> g_errors;

static uint8_t* reader(const char* name, int* len) {
	std::string n(name);
	if (n.rfind("./script/", 0) == 0) n = n.substr(9);
	FILE* f = nullptr;
	for (const auto& dir : g_script_dirs) {
		std::string path = dir + "/" + n;
		if ((f = std::fopen(path.c_str(), "rb"))) break;
	}
	if (!f) return nullptr;
	std::fseek(f, 0, SEEK_END); long sz = std::ftell(f); std::fseek(f, 0, SEEK_SET);
	g_buf.resize(sz + 1);
	*len = (int)std::fread(g_buf.data(), 1, sz, f);
	std::fclose(f);
	return g_buf.data();
}
static uint32_t sc_read_card(uint32_t code, card_data* data) {
	auto it = g_cards.find(code);
	if (it == g_cards.end()) { data->clear(); return 0; }
	*data = it->second;
	return 0;
}
static uint32_t msg_handler(intptr_t pduel, uint32_t type) {
	char buf[65536];
	get_log_message(pduel, buf);
	g_errors.push_back(buf);
	return 0;
}

static bool read_db(const char* path, std::vector<uint32_t>* codes);

int main(int argc, char** argv) {
	bool rush = false;
	std::vector<const char*> data;
	while (argc > 1 && argv[1][0] == '-') {
		if (!std::strcmp(argv[1], "--rush")) { rush = true; --argc; ++argv; }
		else if (!std::strcmp(argv[1], "--data") && argc > 2) { data.push_back(argv[2]); argc -= 2; argv += 2; }
		else break;
	}
	if (argc < 3) { std::fprintf(stderr, "usage: %s [--rush] [--data other.cdb]... cards.cdb script_dir...\n", argv[0]); return 2; }
	for (int i = 2; i < argc; ++i) g_script_dirs.push_back(argv[i]);
	for (const char* path : data)
		if (!read_db(path, nullptr)) return 2;
	std::vector<uint32_t> codes;
	if (!read_db(argv[1], &codes)) return 2;
	set_script_reader(reader);
	set_card_reader(sc_read_card);
	set_message_handler(msg_handler);
	int fail = 0;
	for (uint32_t code : codes) {
		g_errors.clear();
		intptr_t pduel = create_duel(code);
		set_player_info(pduel, 0, 8000, 5, 1);
		set_player_info(pduel, 1, 8000, 5, 1);
		if (rush) preset_duel_options(pduel, DUEL_RUSH);
		new_card(pduel, code, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
		end_duel(pduel);
		if (!g_errors.empty()) {
			++fail;
			std::printf("FAIL %u %s\n", code, g_errors[0].c_str());
		}
	}
	std::printf("TOTAL %zu FAIL %d\n", codes.size(), fail);
	return fail ? 1 : 0;
}

// reads a card database into g_cards; codes (if given) gets the codes to check
static bool read_db(const char* path, std::vector<uint32_t>* codes) {
	sqlite3* db;
	if (sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nullptr) != SQLITE_OK) return false;
	sqlite3_stmt* st;
	sqlite3_prepare_v2(db, "SELECT d.id,d.alias,d.setcode,d.type,d.atk,d.def,d.level,d.race,d.attribute,t.name FROM datas d LEFT JOIN texts t ON t.id = d.id", -1, &st, nullptr);
	while (sqlite3_step(st) == SQLITE_ROW) {
		card_data cd;
		cd.code = sqlite3_column_int(st, 0);
		cd.alias = sqlite3_column_int(st, 1);
		if (sqlite3_column_type(st, 2) == SQLITE_BLOB) {
			int n = sqlite3_column_bytes(st, 2) / 2;
			const uint8_t* b = (const uint8_t*)sqlite3_column_blob(st, 2);
			for (int i = 0; i < n && i < SIZE_SETCODE; ++i) cd.setcode[i] = b[2*i] | (b[2*i+1] << 8);
		} else {
			write_setcode(cd.setcode, (uint64_t)sqlite3_column_int64(st, 2));
		}
		cd.type = sqlite3_column_int(st, 3);
		cd.attack = sqlite3_column_int(st, 4);
		cd.defense = sqlite3_column_int(st, 5);
		if (cd.type & TYPE_LINK) { cd.link_marker = cd.defense; cd.defense = 0; }
		uint32_t lv = (uint32_t)sqlite3_column_int64(st, 6);
		cd.level = lv & 0xff; cd.lscale = (lv >> 24) & 0xff; cd.rscale = (lv >> 16) & 0xff;
		cd.race = sqlite3_column_int(st, 7);
		cd.attribute = sqlite3_column_int(st, 8);
		// same rule as the client (DataManager): an alias that is not an alternative artwork
		// is the card's duel name, and the card keeps its own script
		if (cd.alias && !(cd.type & TYPE_TOKEN) &&
		    (!(cd.alias < cd.code + CARD_ARTWORK_VERSIONS_OFFSET && cd.code < cd.alias + CARD_ARTWORK_VERSIONS_OFFSET)
		     || is_pre_errata(sqlite3_column_text(st, 9)))) {
			cd.rule_code = cd.alias;
			cd.alias = 0;
		}
		g_cards[cd.code] = cd;
		if (codes && !(cd.type & TYPE_TOKEN)) codes->push_back(cd.code);
	}
	sqlite3_finalize(st); sqlite3_close(db);
	return true;
}
