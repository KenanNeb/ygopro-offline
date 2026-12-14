// Rush cards whose effects refer to names that are not real cards (Project Ignis "hidden" entries with
// no script: "OuTerverSe" 160022200, "The Legacy of Zeil" 160027200, "The Mysterious Liliputians" 160220000).
// Checks that the names apply in the Graveyard and that the effects that look for them work:
// - "The Royal Crown/Sword of Zeil" are "The Legacy of Zeil" in the GY, and "Knight of the Hollowed Grounds"
//   adds them to the hand;
// - "The Connected Liliputians" is "The Mysterious Liliputians" in the GY, and another copy places it on top
//   of the Deck;
// - "OuTerverSe Acid Blob" is "OuTerverSe" in the GY, and another copy's bonus effect (needs an "OuTerverSe"
//   in the GY) lowers an opponent's monster's ATK by 500.
// Build and run from the repository root:
//   g++ -O2 -std=c++17 -o tools/script_check/name_cards_test tools/script_check/name_cards_test.cpp \
//       bin/release/libocgcore.a bin/release/liblua.a -Ilua/src -lsqlite3 && tools/script_check/name_cards_test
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

static constexpr uint32_t ZEIL = 160027200, OUTERVERSE = 160022200, LILIPUTIANS = 160220000;
static constexpr uint32_t CROWN = 160027021, SWORD = 160027022, KNIGHT = 160027025;
static constexpr uint32_t CONNECTED = 160220053, ACID_BLOB = 160022001;
static constexpr uint32_t FODDER = 160003000, FILLER = 160001000;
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

static bool g_yes = true;
// Answers every choice except the idle command; card choices take as many cards as allowed.
static uint16_t run(intptr_t pduel) {
	field* f = ((duel*)pduel)->game_field;
	uint8_t msg[0x20000];
	for(int guard = 0; guard < 500; ++guard) {
		uint32_t r = process(pduel);
		get_message(pduel, msg);
		if(r & PROCESSOR_END) { std::printf("     duel ended\n"); return 0; }
		if(!(r & PROCESSOR_WAITING)) continue;
		if(f->core.units.empty()) { std::printf("     no unit\n"); return 0; }
		auto& u = *f->core.units.begin();
		switch(u.type) {
		case PROCESSOR_SELECT_PLACE: {
			uint8_t p = (uint8_t)u.arg1;
			uint32_t flag = (uint32_t)u.arg2; // zones that cannot be chosen
			uint8_t resp[3] = { p, LOCATION_MZONE, 0 };
			for(uint8_t s = 0; s < 5; ++s)
				if(!(flag & (1u << s))) { resp[2] = s; break; }
			set_responseb(pduel, resp);
			break;
		}
		case PROCESSOR_SELECT_CARD:
		case PROCESSOR_SELECT_TRIBUTE:
		case PROCESSOR_SELECT_TRIBUTE_P: {
			uint8_t min = (uint8_t)(u.arg2 & 0xff), max = (uint8_t)((u.arg2 >> 16) & 0xff);
			uint8_t n = u.type == PROCESSOR_SELECT_CARD ? max : min;
			if(n > f->core.select_cards.size()) n = (uint8_t)f->core.select_cards.size();
			if(n < min) n = min;
			uint8_t resp[64] = { n };
			for(uint8_t i = 0; i < n; ++i) resp[i + 1] = i;
			set_responseb(pduel, resp);
			break;
		}
		case PROCESSOR_SORT_CARD: { uint8_t resp[1] = { 0xff }; set_responseb(pduel, resp); break; }
		case PROCESSOR_SELECT_POSITION: set_responsei(pduel, POS_FACEUP_ATTACK); break;
		case PROCESSOR_SELECT_CHAIN: set_responsei(pduel, -1); break;
		case PROCESSOR_SELECT_YESNO:
		case PROCESSOR_SELECT_EFFECTYN: set_responsei(pduel, g_yes ? 1 : 0); break;
		case PROCESSOR_SELECT_OPTION: set_responsei(pduel, 0); break;
		case PROCESSOR_SELECT_IDLECMD:
		case PROCESSOR_SELECT_BATTLECMD: return u.type;
		default:
			if(u.type >= PROCESSOR_SELECT_IDLECMD && u.type <= PROCESSOR_SELECT_TRIBUTE) return u.type;
			break; // an operation still running (Lua coroutine): process again
		}
	}
	std::printf("     guard hit\n");
	return 0;
}

static field* F;
static bool is_code(card* c, uint32_t code) { return c->get_code() == code || c->get_another_code() == code; }
static card* find(uint32_t code, uint8_t loc, uint8_t p = 0) {
	auto& pl = F->player[p];
	card_vector* lists[] = { &pl.list_hand, &pl.list_grave, &pl.list_main, &pl.list_mzone };
	uint8_t locs[] = { LOCATION_HAND, LOCATION_GRAVE, LOCATION_DECK, LOCATION_MZONE };
	for(int i = 0; i < 4; ++i)
		if(locs[i] & loc)
			for(card* c : *lists[i])
				if(c && c->data.code == code) return c;
	return nullptr;
}
static int count(uint32_t code, uint8_t loc, uint8_t p = 0) {
	int n = 0;
	auto& pl = F->player[p];
	card_vector* lists[] = { &pl.list_hand, &pl.list_grave, &pl.list_main, &pl.list_mzone };
	uint8_t locs[] = { LOCATION_HAND, LOCATION_GRAVE, LOCATION_DECK, LOCATION_MZONE };
	for(int i = 0; i < 4; ++i)
		if(locs[i] & loc)
			for(card* c : *lists[i])
				if(c && c->data.code == code) ++n;
	return n;
}
static bool summon(intptr_t pduel, uint32_t code) {
	for(size_t i = 0; i < F->core.summonable_cards.size(); ++i)
		if(F->core.summonable_cards[i]->data.code == code) {
			set_responsei(pduel, (int32_t)(i << 16));
			uint16_t t = run(pduel);
			if(t != PROCESSOR_SELECT_IDLECMD) std::printf("     summon %u stopped at processor %u\n", code, t);
			return t == PROCESSOR_SELECT_IDLECMD;
		}
	std::printf("     %u is not summonable (%zu summonable)\n", code, F->core.summonable_cards.size());
	return false;
}
static bool activate(intptr_t pduel, uint32_t code) {
	for(size_t i = 0; i < F->core.select_chains.size(); ++i)
		if(F->core.select_chains[i].triggering_effect->get_handler()->data.code == code) {
			set_responsei(pduel, (int32_t)((i << 16) | 5));
			uint16_t t = run(pduel);
			if(t != PROCESSOR_SELECT_IDLECMD) std::printf("     effect of %u stopped at processor %u\n", code, t);
			return t == PROCESSOR_SELECT_IDLECMD;
		}
	std::printf("     %u cannot activate (%zu activatable)\n", code, F->core.select_chains.size());
	return false;
}

int main() {
	load_db("cards.cdb");
	load_db("expansions/rush.cdb");
	set_script_reader(reader);
	set_card_reader(mt_read_card);
	set_message_handler(on_message);
	intptr_t pduel = create_duel(42);
	F = ((duel*)pduel)->game_field;
	set_player_info(pduel, 0, 8000, 4, 1);
	set_player_info(pduel, 1, 8000, 4, 1);
	preset_duel_options(pduel, DUEL_RUSH | DUEL_PSEUDO_SHUFFLE);
	// filler first: the last cards added are drawn first
	for(int p = 0; p < 2; ++p)
		for(int i = 0; i < 30; ++i)
			new_card(pduel, FILLER, p, p, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	for(uint32_t code : { FILLER, FILLER, ACID_BLOB, CONNECTED, KNIGHT })
		new_card(pduel, code, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	for(uint32_t code : { CROWN, SWORD, CONNECTED, ACID_BLOB })
		new_card(pduel, code, 0, 0, LOCATION_GRAVE, 0, POS_FACEUP);
	new_card(pduel, FODDER, 0, 0, LOCATION_MZONE, 1, POS_FACEUP_ATTACK);
	new_card(pduel, FODDER, 0, 0, LOCATION_MZONE, 3, POS_FACEUP_ATTACK);
	new_card(pduel, FILLER, 1, 1, LOCATION_MZONE, 2, POS_FACEUP_ATTACK);
	start_duel(pduel, (5u << 16) | DUEL_RUSH | DUEL_PSEUDO_SHUFFLE);

	uint16_t t = run(pduel);
	check(t == PROCESSOR_SELECT_IDLECMD, "player 0 is in Main Phase 1", t, PROCESSOR_SELECT_IDLECMD);

	// names in the Graveyard
	for(uint32_t code : { CROWN, SWORD }) {
		card* c = find(code, LOCATION_GRAVE);
		check(c && is_code(c, ZEIL), "Royal Crown/Sword of Zeil is \"The Legacy of Zeil\" in the GY", c ? c->get_code() : 0, ZEIL);
	}
	card* gc = find(CONNECTED, LOCATION_GRAVE);
	check(gc && is_code(gc, LILIPUTIANS), "Connected Liliputians is \"The Mysterious Liliputians\" in the GY", gc ? gc->get_code() : 0, LILIPUTIANS);
	card* ga = find(ACID_BLOB, LOCATION_GRAVE);
	check(ga && is_code(ga, OUTERVERSE), "Acid Blob is \"OuTerverSe\" in the GY", ga ? ga->get_code() : 0, OUTERVERSE);
	card* hc = find(CONNECTED, LOCATION_HAND);
	check(hc && !is_code(hc, LILIPUTIANS), "in the hand it keeps its own name", hc ? hc->get_code() : 0, CONNECTED);

	// Knight of the Hollowed Grounds: Tribute Summon, then add up to 2 "The Legacy of Zeil" from the GY
	check(summon(pduel, KNIGHT), "Knight of the Hollowed Grounds is Tribute Summoned", 0, 0);
	check(activate(pduel, KNIGHT), "Knight's effect resolves", 0, 0);
	check(count(CROWN, LOCATION_HAND) == 1 && count(SWORD, LOCATION_HAND) == 1,
		"Crown and Sword (\"The Legacy of Zeil\") added to the hand", count(CROWN, LOCATION_HAND) + count(SWORD, LOCATION_HAND), 2);
	card* hcrown = find(CROWN, LOCATION_HAND);
	check(hcrown && !is_code(hcrown, ZEIL), "Crown is not \"The Legacy of Zeil\" in the hand", hcrown ? hcrown->get_code() : 0, CROWN);

	// The Connected Liliputians: place 1 "The Mysterious Liliputians" from the GY and itself on top of the Deck
	check(summon(pduel, CONNECTED), "Connected Liliputians is Normal Summoned", 0, 0);
	check(activate(pduel, CONNECTED), "Connected Liliputians' effect resolves", 0, 0);
	check(count(CONNECTED, LOCATION_GRAVE) == 0 && count(CONNECTED, LOCATION_MZONE) == 0,
		"both copies left the GY and the field", count(CONNECTED, LOCATION_GRAVE) + count(CONNECTED, LOCATION_MZONE), 0);
	auto& deck = F->player[0].list_main;
	int top = 0;
	for(size_t i = deck.size() >= 2 ? deck.size() - 2 : 0; i < deck.size(); ++i)
		if(deck[i]->data.code == CONNECTED) ++top;
	check(top == 2, "both copies are the top 2 cards of the Deck", top, 2);

	// OuTerverSe Acid Blob: with an "OuTerverSe" in the GY, the opponent's monster loses 500 ATK
	card* opp = F->player[1].list_mzone[2];
	long before = opp ? opp->get_attack() : 0;
	check(summon(pduel, ACID_BLOB), "Acid Blob is Normal Summoned", 0, 0);
	check(activate(pduel, ACID_BLOB), "Acid Blob's effect resolves", 0, 0);
	long after = opp ? opp->get_attack() : 0;
	check(opp && after == before - 500, "opponent's monster loses 500 ATK (\"OuTerverSe\" in the GY)", after, before - 500);

	for(auto& e : g_errors) std::printf("script: %s\n", e.c_str());
	check(g_errors.empty(), "no script errors", (long)g_errors.size(), 0);
	end_duel(pduel);
	std::printf(g_fail ? "FAILED %d\n" : "PASSED\n", g_fail);
	return g_fail ? 1 : 0;
}
