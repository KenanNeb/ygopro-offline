// Rush Duel rules in ocgcore: plays the first two turns of a duel with Normal Monsters only,
// once with DUEL_RUSH and once without, and checks the engine state at each choice.
// Build and run from the repository root:
//   g++ -O2 -std=c++17 -o tools/script_check/rush_test tools/script_check/rush_test.cpp \
//       bin/release/libocgcore.a bin/release/liblua.a -Ilua/src && tools/script_check/rush_test
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>
#include "../../ocgcore/ocgapi.h"
#include "../../ocgcore/duel.h"
#include "../../ocgcore/field.h"
#include "../../ocgcore/card.h"

static std::vector<uint8_t> g_buf;
static constexpr uint32_t NORMAL_LV4 = 549481; // any Normal Monster, Level 4

static uint8_t* reader(const char* name, int* len) {
	std::string n(name);
	if(n.rfind("./script/", 0) == 0) n = n.substr(9);
	FILE* f = std::fopen(("script/" + n).c_str(), "rb");
	if(!f) return nullptr;
	std::fseek(f, 0, SEEK_END); long sz = std::ftell(f); std::fseek(f, 0, SEEK_SET);
	g_buf.resize(sz + 1);
	*len = (int)std::fread(g_buf.data(), 1, sz, f);
	std::fclose(f);
	return g_buf.data();
}
static uint32_t rt_read_card(uint32_t code, card_data* data) {
	data->clear();
	data->code = code;
	data->type = TYPE_MONSTER | TYPE_NORMAL;
	data->level = 4;
	data->attack = 1500;
	data->defense = 1000;
	data->race = RACE_WARRIOR;
	data->attribute = ATTRIBUTE_EARTH;
	return 0;
}
static uint32_t on_message(intptr_t, uint32_t) { return 0; }

static int g_fail = 0;
static void check(bool ok, const char* what, long got, long want) {
	std::printf("%s %s (got %ld, want %ld)\n", ok ? "ok  " : "FAIL", what, got, want);
	if(!ok) ++g_fail;
}

// Runs the engine until it waits for a choice; answers zone choices with the first usable
// Main Monster Zone. Returns the processor type of the choice, or 0 when the duel ended.
static uint16_t run(intptr_t pduel) {
	duel* pd = (duel*)pduel;
	field* f = pd->game_field;
	uint8_t msg[0x20000];
	for(;;) {
		uint32_t r = process(pduel);
		get_message(pduel, msg);
		if(r & PROCESSOR_END) return 0;
		if(!(r & PROCESSOR_WAITING)) continue; // messages only, keep going
		if(f->core.units.empty()) return 0;
		uint16_t type = f->core.units.begin()->type;
		if(type == PROCESSOR_SELECT_PLACE) {
			uint8_t p = (uint8_t)f->core.units.begin()->arg1;
			uint8_t resp[3] = { p, LOCATION_MZONE, 0 };
			for(uint8_t s = 0; s < 5; ++s)
				if(f->is_location_useable(p, LOCATION_MZONE, s)) { resp[2] = s; break; }
			set_responseb(pduel, resp);
			continue;
		}
		if(type == PROCESSOR_SELECT_CHAIN) { set_responsei(pduel, -1); continue; } // no chain
		if(type == PROCESSOR_SELECT_YESNO || type == PROCESSOR_SELECT_EFFECTYN) { set_responsei(pduel, 0); continue; }
		return type;
	}
}

static void play(bool rush) {
	std::printf("== %s\n", rush ? "Rush Duel" : "normal duel");
	intptr_t pduel = create_duel(1234);
	duel* pd = (duel*)pduel;
	field* f = pd->game_field;
	set_player_info(pduel, 0, 8000, 4, 1);
	set_player_info(pduel, 1, 8000, 2, 1); // small start hand: shows "draw until 5"
	for(int p = 0; p < 2; ++p)
		for(int i = 0; i < 20; ++i)
			new_card(pduel, NORMAL_LV4, p, p, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
	start_duel(pduel, (5u << 16) | (rush ? DUEL_RUSH : 0));

	// turn 1, player 0
	uint16_t t = run(pduel);
	check(t == PROCESSOR_SELECT_IDLECMD && f->infos.phase == PHASE_MAIN1, "turn 1 starts in Main Phase 1", f->infos.phase, PHASE_MAIN1);
	check(query_field_count(pduel, 0, LOCATION_HAND) == (rush ? 5 : 4), "turn 1 hand (Rush: first-turn draw)", query_field_count(pduel, 0, LOCATION_HAND), rush ? 5 : 4);
	check(f->player[0].disabled_location == (rush ? 0x1171u : 0u), "zones closed by the 3-column field", f->player[0].disabled_location, rush ? 0x1171 : 0);
	int summons = 0;
	while(t == PROCESSOR_SELECT_IDLECMD && !f->core.summonable_cards.empty() && summons < 5) {
		set_responsei(pduel, 0); // Normal Summon the first summonable card
		t = run(pduel);
		++summons;
	}
	check(summons == (rush ? 3 : 1), "Normal Summons in turn 1 (Rush: unlimited, 3 zones)", summons, rush ? 3 : 1);
	uint32_t used = 0;
	for(uint8_t s = 0; s < 7; ++s)
		if(f->player[0].list_mzone[s]) used |= 1u << s;
	check(used == (rush ? 0xEu : 0x1u), "occupied Main Monster Zones", used, rush ? 0xE : 0x1);
	set_responsei(pduel, 7); // to End Phase

	// turn 2, player 1
	t = run(pduel);
	check(t == PROCESSOR_SELECT_IDLECMD && f->infos.turn_player == 1, "turn 2 is player 1's", f->infos.turn_player, 1);
	check(query_field_count(pduel, 1, LOCATION_HAND) == (rush ? 5 : 3), "turn 2 hand (Rush: draw until 5)", query_field_count(pduel, 1, LOCATION_HAND), rush ? 5 : 3);
	check(f->core.to_bp, "Battle Phase is offered", f->core.to_bp, 1);
	set_responsei(pduel, 6); // to Battle Phase
	t = run(pduel);
	check(f->core.to_m2 == (rush ? 0 : 1), "Main Phase 2 is offered after battle", f->core.to_m2, rush ? 0 : 1);
	end_duel(pduel);
}

int main() {
	set_script_reader(reader);
	set_card_reader(rt_read_card);
	set_message_handler(on_message);
	play(false);
	play(true);
	std::printf(g_fail ? "FAILED %d\n" : "PASSED\n", g_fail);
	return g_fail ? 1 : 0;
}
