// "Swordstalker" in a real duel. The printed card (50005633) is a Normal Monster and has no script by design;
// its two anime versions in expansions/anime.cdb name it as their alias and carry their own scripts:
//   - "Swordstalker (Manga)" (511600166): gains ATK equal to 20% of the combined ATK of the monsters in your
//     Graveyard that were destroyed by battle
//   - "Swordstalker (Anime)" (810000114): when it is Summoned and a monster you control was destroyed by battle
//     last turn, you can make it gain 20% of its current ATK
// The game (gframe/data_manager.cpp) turns an alias that is not an alternative artwork into the card's duel
// name (rule_code), so each anime version runs its own script and not the Normal Monster's. This test reads
// the databases the same way and plays:
//   turn 1 (player 0): "Swordstalker (Manga)" and "Yaiba Robo" (1000 ATK) are on the field
//   turn 2 (player 1): "Vorse Raider" destroys "Yaiba Robo" by battle -> Manga version: 2000 + 1000/5 = 2200
//   turn 3 (player 0): Tribute Summon "Swordstalker (Anime)" with the Manga version, use its effect -> 2400
// Build and run from the repository root:
//   g++ -O2 -std=c++17 -o tools/script_check/swordstalker_test tools/script_check/swordstalker_test.cpp \
//       bin/release/libocgcore.a bin/release/liblua.a -Ilua/src -lsqlite3 && tools/script_check/swordstalker_test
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

static constexpr uint32_t SWORDSTALKER = 50005633, MANGA = 511600166, ANIME = 810000114;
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

static bool g_use_anime = false;   // answer "yes" to Swordstalker (Anime)'s effect
static bool g_anime_offered = false;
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
				if(f->core.select_chains[i].triggering_effect->get_handler()->data.code == ANIME) {
					g_anime_offered = true;
					if(g_use_anime) idx = (int)i;
				}
			set_responsei(pduel, idx);
			break;
		}
		case PROCESSOR_SELECT_EFFECTYN: {
			card* c = (card*)u.ptarget;
			bool anime = c && c->data.code == ANIME;
			if(anime) g_anime_offered = true;
			set_responsei(pduel, anime && g_use_anime ? 1 : 0);
			break;
		}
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
static int index_of(const card_vector& list, uint32_t code) {
	for(size_t i = 0; i < list.size(); ++i)
		if(list[i]->data.code == code) return (int)i;
	return -1;
}
static card* on_field(field* f, uint8_t p, uint32_t code) {
	for(card* c : f->player[p].list_mzone)
		if(c && c->data.code == code) return c;
	return nullptr;
}

int main() {
	load_db("cards.cdb");
	load_db("expansions/anime.cdb");
	set_script_reader(reader);
	set_card_reader(test_read_card);
	set_message_handler(on_message);
	check(g_cards[SWORDSTALKER].type == (TYPE_MONSTER | TYPE_NORMAL), "the printed Swordstalker is a Normal Monster",
	      (long)g_cards[SWORDSTALKER].type, TYPE_MONSTER | TYPE_NORMAL);
	for(uint32_t code : { MANGA, ANIME })
		check(g_cards[code].get_original_code() == code && g_cards[code].rule_code == SWORDSTALKER,
		      "an anime version keeps its own script and is named Swordstalker in a duel",
		      (long)g_cards[code].get_original_code(), (long)code);

	intptr_t pduel = create_duel(11);
	field* f = ((duel*)pduel)->game_field;
	set_player_info(pduel, 0, 8000, 5, 1);
	set_player_info(pduel, 1, 8000, 5, 1);
	for(int i = 0; i < 30; ++i) new_card(pduel, FILLER, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	for(int i = 0; i < 30; ++i) new_card(pduel, FILLER, 1, 1, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	new_card(pduel, MANGA, 0, 0, LOCATION_MZONE, 0, POS_FACEUP_ATTACK);
	new_card(pduel, YAIBA, 0, 0, LOCATION_MZONE, 1, POS_FACEUP_ATTACK);
	new_card(pduel, ANIME, 0, 0, LOCATION_HAND, 0, POS_FACEDOWN_DEFENSE);
	new_card(pduel, RAIDER, 1, 1, LOCATION_HAND, 0, POS_FACEDOWN_DEFENSE);
	start_duel(pduel, (4u << 16) | DUEL_PSEUDO_SHUFFLE); // Master Rule 4

	// turn 1, player 0
	uint16_t t = run(pduel);
	check(t == PROCESSOR_SELECT_IDLECMD && f->infos.turn_player == 0, "turn 1: player 0 is in Main Phase 1", t, PROCESSOR_SELECT_IDLECMD);
	card* manga = on_field(f, 0, MANGA);
	check(manga != nullptr, "Swordstalker (Manga) is on the field", manga != nullptr, 1);
	if(!manga) return 1;
	check(manga->get_attack() == 2000, "Manga: no monster destroyed by battle yet", manga->get_attack(), 2000);
	set_responsei(pduel, 7); // End Phase

	// turn 2, player 1: Vorse Raider attacks Yaiba Robo
	t = run(pduel);
	check(t == PROCESSOR_SELECT_IDLECMD && f->infos.turn_player == 1, "turn 2: player 1 is in Main Phase 1", t, PROCESSOR_SELECT_IDLECMD);
	int idx = index_of(f->core.summonable_cards, RAIDER);
	check(idx >= 0, "Vorse Raider can be Normal Summoned", idx, 0);
	set_responsei(pduel, (idx << 16) | 0);
	t = run(pduel);
	set_responsei(pduel, 6); // Battle Phase
	t = run(pduel);
	check(t == PROCESSOR_SELECT_BATTLECMD, "player 1 is in the Battle Phase", t, PROCESSOR_SELECT_BATTLECMD);
	idx = index_of(f->core.attackable_cards, RAIDER);
	set_responsei(pduel, (idx << 16) | 1);
	t = run(pduel);
	check(t == PROCESSOR_SELECT_CARD, "Vorse Raider chooses an attack target", t, PROCESSOR_SELECT_CARD);
	idx = index_of(f->core.select_cards, YAIBA);
	uint8_t target[2] = { 1, (uint8_t)idx };
	set_responseb(pduel, target);
	t = run(pduel);
	check(index_of(f->player[0].list_grave, YAIBA) >= 0, "Yaiba Robo was destroyed by battle", index_of(f->player[0].list_grave, YAIBA), 0);
	check(manga->get_attack() == 2200, "Manga: gains 20% of Yaiba Robo's 1000 ATK", manga->get_attack(), 2200);
	set_responsei(pduel, 3); // End Phase

	// turn 3, player 0: Tribute Summon Swordstalker (Anime) with the Manga version
	t = run(pduel);
	check(t == PROCESSOR_SELECT_IDLECMD && f->infos.turn_player == 0, "turn 3: player 0 is in Main Phase 1", t, PROCESSOR_SELECT_IDLECMD);
	idx = index_of(f->core.summonable_cards, ANIME);
	check(idx >= 0, "Swordstalker (Anime) can be Tribute Summoned", idx, 0);
	g_use_anime = true;
	set_responsei(pduel, (idx << 16) | 0);
	t = run(pduel);
	if(t == PROCESSOR_SELECT_TRIBUTE_P || t == PROCESSOR_SELECT_TRIBUTE || t == PROCESSOR_SELECT_CARD) {
		idx = index_of(f->core.select_cards, MANGA);
		uint8_t tribute[2] = { 1, (uint8_t)(idx < 0 ? 0 : idx) };
		set_responseb(pduel, tribute);
		t = run(pduel);
	}
	card* anime = on_field(f, 0, ANIME);
	check(anime != nullptr, "Swordstalker (Anime) is on the field", anime != nullptr, 1);
	check(g_anime_offered, "its effect is offered after Yaiba Robo was destroyed by battle last turn", g_anime_offered, 1);
	if(anime)
		check(anime->get_attack() == 2400, "Anime: gains 20% of its 2000 ATK", anime->get_attack(), 2400);

	for(auto& e : g_errors) std::printf("script: %s\n", e.c_str());
	check(g_errors.empty(), "no script errors", (long)g_errors.size(), 0);
	end_duel(pduel);
	std::printf(g_fail ? "FAILED %d\n" : "PASSED\n", g_fail);
	return g_fail ? 1 : 0;
}
