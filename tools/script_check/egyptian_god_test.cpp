// The newest Egyptian God support (Project Ignis pre-release scripts in expansions/anime.cdb) in a real duel.
// Checks:
//   - "The Three Skyblaster Musketeers of Summoning God": discard it, add a Spell/Trap that mentions
//     "Slifer the Sky Dragon" from the Deck (a TDOANE card, so EDOPro's Card.ListsCode must see
//     aux.AddCodeList), Special Summon it from the GY by revealing Slifer, then Tribute it as 3 Tributes
//     for Slifer's Tribute Summon
//   - "Counterattack Hand": while you control Slifer, draw 2
//   - "Lightning Blast": add Slifer from the GY to the hand
//   - "Lightning Blast": when Slifer activates its effect (the opponent Normal Summons), negate and destroy
//     a face-up effect monster the opponent controls
//   - "Obelisk the Tormentor, the Pharaoh's Memory": drawn by "Pot of Greed" after "Dark Hole" destroyed
//     3 of your monsters this turn: Special Summon them, Tribute them, Special Summon Obelisk, destroy the
//     opponent's monsters and halve their LP
//   - "The Winged Dragon of Ra, Sun God of Darkness" (expansions/konami.cdb): Fusion Summon it with Ra and
//     3 printed "Sun God" monsters, discard 2 "Sun God" cards to send 2 of 3 monsters to the GY, stay on the
//     field through "Dark Hole", then attack with the LP paid and the ATK of the "Sun God" monsters in the GY
// Build and run from the repository root:
//   g++ -O2 -std=c++17 -o tools/script_check/egyptian_god_test tools/script_check/egyptian_god_test.cpp \
//       bin/release/libocgcore.a bin/release/liblua.a -Ilua/src -lsqlite3 && tools/script_check/egyptian_god_test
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

static constexpr uint32_t MUSKETEERS = 97426608, COUNTERATTACK = 100457005, LIGHTNING = 100457006;
static constexpr uint32_t PHARAOH_OBELISK = 10000110;
static constexpr uint32_t SLIFER = 10000020, THUNDERFORCE = 42469671; // TDOANE cards
static constexpr uint32_t FILLER = 89631139; // Blue-Eyes White Dragon
static constexpr uint32_t CYBER_DRAGON = 70095154, WARWOLF = 69247929; // Effect / Normal Monster
static constexpr uint32_t DARK_HOLE = 53129443, POT_OF_GREED = 55144522;
static constexpr uint32_t DAI_SOJO = 41090784; // Ice Barrier monsters can't be destroyed by Spell/Trap effects
static constexpr uint32_t DARKNESS_RA = 10000101, RA = 10000010, POLYMERIZATION = 24094653;
static constexpr uint32_t HELPOEMER = 82951145, GIL_GARTH = 45430558, VISER = 81839663; // ATK 2000, 1800, 800
static constexpr uint32_t IMMORTAL_SUN_GOD = 58406693, SUN_GOD_DOMINATION = 43266500;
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
static uint32_t g_chain_code = 0;
static uint8_t g_select = 0; // how many cards the next choice of cards takes, if more than it must
static void check(bool ok, const char* what, long got, long want) {
	std::printf("%s %s (got %ld, want %ld)\n", ok ? "ok  " : "FAIL", what, got, want);
	if(!ok) ++g_fail;
}

// Answers every choice except the idle command and tributes with the first possible answer;
// a yes/no question gets "yes"; a chance to chain is passed unless it offers g_chain_code.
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
			bool found = false;
			for(uint8_t s = 0; s < 7 && !found; ++s)
				if(!(flag & (1u << s))) { resp[2] = s; found = true; }
			for(uint8_t s = 0; s < 5 && !found; ++s)
				if(!(flag & (1u << (s + 8)))) { resp[1] = LOCATION_SZONE; resp[2] = s; found = true; }
			set_responseb(pduel, resp);
			break;
		}
		case PROCESSOR_SELECT_DISFIELD: { // as many zones as asked, the first ones that can be chosen
			uint8_t resp[96] = {}, n = 0;
			for(uint8_t bit = 0; bit < 32 && n < (uint8_t)u.arg3; ++bit) {
				if((uint32_t)u.arg2 & (1u << bit)) continue;
				resp[3 * n] = (uint8_t)(bit < 16 ? u.arg1 : 1 - u.arg1);
				resp[3 * n + 1] = (bit & 8) ? LOCATION_SZONE : LOCATION_MZONE;
				resp[3 * n++ + 2] = bit & 7;
			}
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
			if(g_select > min) { min = g_select; g_select = 0; }
			uint8_t resp[64] = { min };
			for(uint8_t i = 0; i < min; ++i) resp[i + 1] = i;
			set_responseb(pduel, resp);
			break;
		}
		case PROCESSOR_SELECT_POSITION: set_responsei(pduel, POS_FACEUP_ATTACK); break;
		case PROCESSOR_SELECT_CHAIN: {
			// chain only the card a check asks for (g_chain_code), once
			int pick = -1;
			for(size_t i = 0; g_chain_code && i < f->core.select_chains.size(); ++i)
				if(f->core.select_chains[i].triggering_effect->get_handler()->data.code == g_chain_code) pick = (int)i;
			if(pick >= 0) g_chain_code = 0;
			set_responsei(pduel, pick);
			break;
		}
		case PROCESSOR_SELECT_YESNO:
		case PROCESSOR_SELECT_EFFECTYN: set_responsei(pduel, 1); break;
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
		if(c && c->data.code == code) ++n;
	return n;
}
static int chain_index(field* f, uint32_t code) {
	for(size_t i = 0; i < f->core.select_chains.size(); ++i)
		if(f->core.select_chains[i].triggering_effect->get_handler()->data.code == code) return (int)i;
	return -1;
}
static int activate(intptr_t pduel, field* f, uint32_t code, const char* what) {
	int idx = chain_index(f, code);
	check(idx >= 0, what, idx, 0);
	if(idx < 0) return 0;
	set_responsei(pduel, (idx << 16) | 5);
	return run(pduel);
}

static void musketeers_duel() {
	std::printf("-- Musketeers, Counterattack Hand, Lightning Blast's search\n");
	intptr_t pduel = create_duel(7);
	field* f = ((duel*)pduel)->game_field;
	set_player_info(pduel, 0, 8000, 5, 1);
	set_player_info(pduel, 1, 8000, 5, 1);
	// first cards added are at the bottom of the Deck; the last ones are drawn first
	new_card(pduel, THUNDERFORCE, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	for(int i = 0; i < 30; ++i) new_card(pduel, FILLER, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	for(int i = 0; i < 35; ++i) new_card(pduel, FILLER, 1, 1, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	for(uint32_t code : { MUSKETEERS, SLIFER, COUNTERATTACK, PHARAOH_OBELISK })
		new_card(pduel, code, 0, 0, LOCATION_HAND, 0, POS_FACEDOWN_DEFENSE);
	new_card(pduel, SLIFER, 0, 0, LOCATION_GRAVE, 0, POS_FACEUP);
	new_card(pduel, LIGHTNING, 0, 0, LOCATION_SZONE, 0, POS_FACEDOWN);
	start_duel(pduel, (4u << 16) | DUEL_PSEUDO_SHUFFLE); // Master Rule 4

	uint16_t t = run(pduel);
	check(t == PROCESSOR_SELECT_IDLECMD, "player 0 is in Main Phase 1", t, PROCESSOR_SELECT_IDLECMD);
	auto& p0 = f->player[0];

	// Musketeers (hand): discard it; the only card in the Deck that fits is TDOANE's "Thunderforce Attack"
	t = activate(pduel, f, MUSKETEERS, "Musketeers' search can be activated from the hand");
	check(count(p0.list_grave, MUSKETEERS) == 1, "Musketeers was discarded", count(p0.list_grave, MUSKETEERS), 1);
	check(count(p0.list_hand, THUNDERFORCE) == 1, "Thunderforce Attack (mentions Slifer) was added to the hand",
		count(p0.list_hand, THUNDERFORCE), 1);

	// Musketeers (GY): reveal Slifer in the hand; Special Summon it
	t = activate(pduel, f, MUSKETEERS, "Musketeers' Special Summon can be activated from the GY");
	check(count(p0.list_mzone, MUSKETEERS) == 1, "Musketeers is on the field", count(p0.list_mzone, MUSKETEERS), 1);

	// Tribute Summon Slifer (Level 10, needs 3 Tributes) with Musketeers alone
	int s = -1;
	for(size_t i = 0; i < f->core.summonable_cards.size(); ++i)
		if(f->core.summonable_cards[i]->data.code == SLIFER) s = (int)i;
	check(s >= 0, "Slifer can be Tribute Summoned with Musketeers only", s, 0);
	if(s >= 0) {
		set_responsei(pduel, (s << 16) | 0);
		t = run(pduel);
		if(t == PROCESSOR_SELECT_TRIBUTE_P || t == PROCESSOR_SELECT_TRIBUTE) {
			uint8_t resp[2] = { 1, 0 };
			set_responseb(pduel, resp);
			t = run(pduel);
		}
	}
	check(count(p0.list_mzone, SLIFER) == 1, "Slifer is on the field", count(p0.list_mzone, SLIFER), 1);
	check(count(p0.list_remove, MUSKETEERS) == 1, "Musketeers was banished when it left the field",
		count(p0.list_remove, MUSKETEERS), 1);

	// Counterattack Hand: you control Slifer; draw 2
	size_t hand = p0.list_hand.size();
	t = activate(pduel, f, COUNTERATTACK, "Counterattack Hand can be activated");
	check(p0.list_hand.size() == hand + 1, "hand: -1 Counterattack Hand, +2 drawn", (long)p0.list_hand.size(), (long)hand + 1);

	// Lightning Blast: add Slifer from the GY to the hand
	t = activate(pduel, f, LIGHTNING, "Lightning Blast can be activated");
	check(count(p0.list_hand, SLIFER) == 1, "Slifer went from the GY to the hand", count(p0.list_hand, SLIFER), 1);
	check(count(p0.list_szone, LIGHTNING) == 1, "Lightning Blast stays face-up", count(p0.list_szone, LIGHTNING), 1);

	check(count(p0.list_hand, PHARAOH_OBELISK) == 1, "Obelisk, the Pharaoh's Memory is in the hand",
		count(p0.list_hand, PHARAOH_OBELISK), 1);
	end_duel(pduel);
}

// Player 0 (the opponent of Slifer's owner) Normal Summons a monster: Slifer's effect activates, and
// "Lightning Blast" (face-up) negates and destroys player 0's face-up "Cyber Dragon"
static void lightning_negate_duel() {
	std::printf("-- Lightning Blast's negate\n");
	intptr_t pduel = create_duel(11);
	field* f = ((duel*)pduel)->game_field;
	set_player_info(pduel, 0, 8000, 5, 1);
	set_player_info(pduel, 1, 8000, 5, 1);
	for(int i = 0; i < 35; ++i) new_card(pduel, FILLER, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	for(int i = 0; i < 35; ++i) new_card(pduel, FILLER, 1, 1, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	new_card(pduel, WARWOLF, 0, 0, LOCATION_HAND, 0, POS_FACEDOWN_DEFENSE);
	new_card(pduel, CYBER_DRAGON, 0, 0, LOCATION_MZONE, 0, POS_FACEUP_ATTACK);
	new_card(pduel, SLIFER, 1, 1, LOCATION_MZONE, 0, POS_FACEUP_ATTACK);
	new_card(pduel, LIGHTNING, 1, 1, LOCATION_SZONE, 0, POS_FACEUP);
	start_duel(pduel, (4u << 16) | DUEL_PSEUDO_SHUFFLE);

	uint16_t t = run(pduel);
	check(t == PROCESSOR_SELECT_IDLECMD, "player 0 is in Main Phase 1", t, PROCESSOR_SELECT_IDLECMD);
	int s = -1;
	for(size_t i = 0; i < f->core.summonable_cards.size(); ++i)
		if(f->core.summonable_cards[i]->data.code == WARWOLF) s = (int)i;
	check(s >= 0, "player 0 can Normal Summon Gene-Warped Warwolf", s, 0);
	if(s >= 0) {
		set_responsei(pduel, (s << 16) | 0);
		t = run(pduel);
	}
	auto& p0 = f->player[0];
	check(count(p0.list_grave, CYBER_DRAGON) == 1, "Cyber Dragon was negated and destroyed by Lightning Blast",
		count(p0.list_grave, CYBER_DRAGON), 1);
	check(count(f->player[1].list_szone, LIGHTNING) == 1, "Lightning Blast stays face-up",
		count(f->player[1].list_szone, LIGHTNING), 1);
	end_duel(pduel);
}

static void pharaoh_obelisk_duel() {
	std::printf("-- Obelisk, the Pharaoh's Memory\n");
	intptr_t pduel = create_duel(13);
	field* f = ((duel*)pduel)->game_field;
	set_player_info(pduel, 0, 8000, 5, 1);
	set_player_info(pduel, 1, 8000, 5, 1);
	// the first 5 cards from the top are the opening hand; "Pot of Greed" then draws Obelisk and 1 more
	for(int i = 0; i < 29; ++i) new_card(pduel, FILLER, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	new_card(pduel, FILLER, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	new_card(pduel, PHARAOH_OBELISK, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	for(int i = 0; i < 5; ++i) new_card(pduel, FILLER, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	for(int i = 0; i < 35; ++i) new_card(pduel, FILLER, 1, 1, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	new_card(pduel, DARK_HOLE, 0, 0, LOCATION_HAND, 0, POS_FACEDOWN_DEFENSE);
	new_card(pduel, POT_OF_GREED, 0, 0, LOCATION_HAND, 0, POS_FACEDOWN_DEFENSE);
	for(uint8_t z = 0; z < 3; ++z) new_card(pduel, FILLER, 0, 0, LOCATION_MZONE, z, POS_FACEUP_ATTACK);
	new_card(pduel, DAI_SOJO, 1, 1, LOCATION_MZONE, 0, POS_FACEUP_ATTACK);
	start_duel(pduel, (4u << 16) | DUEL_PSEUDO_SHUFFLE);

	uint16_t t = run(pduel);
	check(t == PROCESSOR_SELECT_IDLECMD, "player 0 is in Main Phase 1", t, PROCESSOR_SELECT_IDLECMD);
	auto& p0 = f->player[0];
	auto& p1 = f->player[1];
	t = activate(pduel, f, DARK_HOLE, "Dark Hole can be activated");
	check(count(p0.list_grave, FILLER) == 3, "Dark Hole destroyed player 0's 3 monsters", count(p0.list_grave, FILLER), 3);
	check(count(p1.list_mzone, DAI_SOJO) == 1, "Dai-sojo was not destroyed by Dark Hole", count(p1.list_mzone, DAI_SOJO), 1);
	g_chain_code = PHARAOH_OBELISK; // its effect when it is drawn
	t = activate(pduel, f, POT_OF_GREED, "Pot of Greed can be activated");
	check(g_chain_code == 0, "Obelisk's effect could be activated when it was drawn", (long)g_chain_code, 0);
	check(count(p0.list_mzone, PHARAOH_OBELISK) == 1, "Obelisk, the Pharaoh's Memory was Special Summoned",
		count(p0.list_mzone, PHARAOH_OBELISK), 1);
	check(count(p0.list_mzone, FILLER) == 0 && count(p0.list_grave, FILLER) == 3,
		"the 3 destroyed monsters were Special Summoned, then Tributed", count(p0.list_grave, FILLER), 3);
	check(count(p1.list_grave, DAI_SOJO) == 1, "player 1's monster was destroyed", count(p1.list_grave, DAI_SOJO), 1);
	check(p1.lp == 4000, "player 1's LP were halved", (long)p1.lp, 4000);
	end_duel(pduel);
}

static void darkness_ra_duel() {
	std::printf("-- The Winged Dragon of Ra, Sun God of Darkness\n");
	intptr_t pduel = create_duel(17);
	field* f = ((duel*)pduel)->game_field;
	set_player_info(pduel, 0, 8000, 0, 1);
	set_player_info(pduel, 1, 20000, 0, 1);
	for(uint8_t p = 0; p < 2; ++p)
		for(int i = 0; i < 35; ++i) new_card(pduel, FILLER, p, p, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	for(uint32_t code : { POLYMERIZATION, RA, HELPOEMER, GIL_GARTH, VISER, IMMORTAL_SUN_GOD, SUN_GOD_DOMINATION, DARK_HOLE })
		new_card(pduel, code, 0, 0, LOCATION_HAND, 0, POS_FACEDOWN_DEFENSE);
	new_card(pduel, DARKNESS_RA, 0, 0, LOCATION_EXTRA, 0, POS_FACEDOWN_DEFENSE);
	new_card(pduel, CYBER_DRAGON, 1, 1, LOCATION_MZONE, 0, POS_FACEUP_ATTACK);
	new_card(pduel, WARWOLF, 1, 1, LOCATION_MZONE, 2, POS_FACEUP_ATTACK);
	new_card(pduel, FILLER, 1, 1, LOCATION_MZONE, 4, POS_FACEUP_ATTACK);
	start_duel(pduel, (4u << 16) | DUEL_PSEUDO_SHUFFLE | DUEL_ATTACK_FIRST_TURN);

	uint16_t t = run(pduel);
	check(t == PROCESSOR_SELECT_IDLECMD, "player 0 is in Main Phase 1", t, PROCESSOR_SELECT_IDLECMD);
	auto& p0 = f->player[0];
	auto& p1 = f->player[1];
	t = activate(pduel, f, POLYMERIZATION, "Polymerization can be activated with Ra and 3 Sun God monsters");
	check(count(p0.list_mzone, DARKNESS_RA) == 1, "it was Fusion Summoned", count(p0.list_mzone, DARKNESS_RA), 1);
	long gone = count(p0.list_grave, RA) + count(p0.list_grave, HELPOEMER) + count(p0.list_grave, GIL_GARTH) + count(p0.list_grave, VISER);
	check(gone == 4, "Ra and the 3 Sun God monsters were its materials", gone, 4);

	g_select = 2;
	t = activate(pduel, f, DARKNESS_RA, "its Quick Effect can be activated in the Main Phase");
	check(count(p0.list_hand, IMMORTAL_SUN_GOD) + count(p0.list_hand, SUN_GOD_DOMINATION) == 0, "2 Sun God cards were discarded",
		count(p0.list_hand, IMMORTAL_SUN_GOD) + count(p0.list_hand, SUN_GOD_DOMINATION), 0);
	check(count(p1.list_grave, CYBER_DRAGON) == 1 && count(p1.list_grave, WARWOLF) == 1 && count(p1.list_mzone, FILLER) == 1,
		"the monsters in the 2 chosen zones went to the GY, the third stays", (long)p1.list_grave.size(), 2);

	t = activate(pduel, f, DARK_HOLE, "Dark Hole can be activated");
	check(count(p1.list_mzone, FILLER) == 0 && count(p0.list_mzone, DARKNESS_RA) == 1,
		"Dark Hole destroys the opponent's monster but not Ra", count(p0.list_mzone, DARKNESS_RA), 1);

	set_responsei(pduel, 6); // to the Battle Phase
	t = run(pduel);
	check(t == PROCESSOR_SELECT_BATTLECMD, "player 0 is in the Battle Phase", t, PROCESSOR_SELECT_BATTLECMD);
	g_chain_code = DARKNESS_RA;
	set_responsei(pduel, 1); // attack with the first monster
	t = run(pduel);
	check(p0.lp == 1, "LP were paid down to 1", (long)p0.lp, 1);
	card* ra = p0.list_mzone[5] ? p0.list_mzone[5] : p0.list_mzone[0];
	const long want = 7999 + 2000 + 1800 + 800;
	check(ra && ra->get_attack() == want, "its ATK is the LP paid + the ATK of the Sun God monsters in the GY", ra ? ra->get_attack() : -1, want);
	check(p1.lp == 20000 - want, "player 1 took that much damage", (long)p1.lp, 20000 - want);
	end_duel(pduel);
}

int main() {
	load_db("cards.cdb");
	load_db("expansions/konami.cdb");
	load_db("expansions/anime.cdb");
	set_script_reader(reader);
	set_card_reader(cc_read_card);
	set_message_handler(on_message);
	musketeers_duel();
	lightning_negate_duel();
	pharaoh_obelisk_duel();
	darkness_ra_duel();
	for(auto& e : g_errors) std::printf("script: %s\n", e.c_str());
	check(g_errors.empty(), "no script errors", (long)g_errors.size(), 0);
	std::printf(g_fail ? "FAILED %d\n" : "PASSED\n", g_fail);
	return g_fail ? 1 : 0;
}
