// The "(Pre-Errata)" anime cards: each one plays with its own script (the card as first printed), not with
// the script of the card it names. Their alias lies within the alternative-artwork range (code + 10), so
// before December 23, 2026 every loader took them for alternative artworks and ran today's errata'd script.
// Checks:
//   - every "(Pre-Errata)" card in the anime database keeps its own code (alias 0) and has the card it
//     names as its duel code (same name for the rules, shares the 3-copy limit)
//   - once in a duel, the card's own class table cNNN has initial_effect, the named card's script is not
//     loaded for it, and the card's code in the duel is the named card's
//   - four cards whose first print differs from the later pre-errata text:
//       Night Assailant (AST-080): the return-to-hand effect does not target
//       Clear World (SOVR-EN099): the EARTH effect does not target
//       Ancient Fairy Dragon (CT06-EN002): destroys 1 Field Spell Card
//       Red-Eyes Darkness Metal Dragon (JUMP-EN030): can banish a face-down Dragon to Special Summon itself
// Build and run from the repository root (after building ocgcore):
//   g++ -O2 -std=c++14 -o tools/tests/pre_errata_test tools/tests/pre_errata_test.cpp gframe/duel_ai.cpp bin/release/libocgcore.a bin/release/liblua.a -Ilua/src -lsqlite3
//   tools/tests/pre_errata_test
#include "duel_harness.h"
#include "../../ocgcore/interpreter.h"
#include "../../ocgcore/effect.h"
#include "lua.h"
#include "lauxlib.h"

static int g_fail = 0;
static void check(bool ok, const char* what) {
	std::printf("%s %s\n", ok ? "ok  " : "FAIL", what);
	if(!ok) ++g_fail;
}

static int g_lua_errors = 0;
static uint32_t on_log(intptr_t pduel, uint32_t) {
	char buf[1024];
	get_log_message(pduel, buf);
	std::printf("  engine: %s\n", buf);
	++g_lua_errors;
	return 0;
}

static std::vector<std::pair<uint32_t, std::string>> pre_errata_cards() {
	std::vector<std::pair<uint32_t, std::string>> out;
	sqlite3* db = nullptr;
	if(sqlite3_open_v2("expansions/anime.cdb", &db, SQLITE_OPEN_READONLY, nullptr) != SQLITE_OK)
		return out;
	sqlite3_stmt* st = nullptr;
	sqlite3_prepare_v2(db, "SELECT id, name FROM texts WHERE name LIKE '%(Pre-Errata)' ORDER BY id", -1, &st, nullptr);
	while(sqlite3_step(st) == SQLITE_ROW)
		out.emplace_back((uint32_t)sqlite3_column_int64(st, 0), (const char*)sqlite3_column_text(st, 1));
	sqlite3_finalize(st);
	sqlite3_close(db);
	return out;
}

static card* find_card(intptr_t pduel, uint32_t code) {
	for(auto* pcard : ((duel*)pduel)->cards)
		if(pcard->data.code == code)
			return pcard;
	return nullptr;
}

static bool global_is_table(lua_State* L, uint32_t code, bool with_initial_effect) {
	char name[24];
	std::snprintf(name, sizeof name, "c%u", code);
	lua_getglobal(L, name);
	bool ok = lua_istable(L, -1);
	if(ok && with_initial_effect) {
		lua_getfield(L, -1, "initial_effect");
		ok = lua_isfunction(L, -1);
		lua_pop(L, 1);
	}
	lua_pop(L, 1);
	return ok;
}

// the card's effect of this event code (any container), or nullptr
static effect* effect_with_code(card* pcard, uint32_t code) {
	for(auto& entry : pcard->indexer)
		if(entry.first->code == code)
			return entry.first;
	return nullptr;
}

static intptr_t new_duel() {
	intptr_t pduel = create_duel(7);
	set_player_info(pduel, 0, 8000, 5, 1);
	set_player_info(pduel, 1, 8000, 5, 1);
	return pduel;
}

// runs a chunk in the duel's Lua state; the chunk returns a boolean
static bool lua_check(intptr_t pduel, const char* chunk) {
	lua_State* L = ((duel*)pduel)->lua->lua_state;
	if(luaL_dostring(L, chunk) != LUA_OK) {
		std::printf("  lua: %s\n", lua_tostring(L, -1));
		lua_pop(L, 1);
		return false;
	}
	bool ok = lua_toboolean(L, -1);
	lua_pop(L, 1);
	return ok;
}

int main() {
	std::setvbuf(stdout, nullptr, _IOLBF, 0);
	init_engine();
	set_message_handler(on_log);

	auto cards = pre_errata_cards();
	check(cards.size() >= 18, "the anime database has the Pre-Errata cards");

	int bad_data = 0;
	for(auto& c : cards) {
		auto it = g_cards.find(c.first);
		if(it == g_cards.end() || it->second.alias != 0 || it->second.rule_code == 0 ||
		   !g_cards.count(it->second.rule_code)) {
			std::printf("  wrong card data: %u %s\n", c.first, c.second.c_str());
			++bad_data;
		}
	}
	check(bad_data == 0, "each Pre-Errata card keeps its own code and counts as the card it names");

	int not_own = 0;
	for(auto& c : cards) {
		const card_data& cd = g_cards[c.first];
		intptr_t pduel = new_duel();
		lua_State* L = ((duel*)pduel)->lua->lua_state;
		int before = g_lua_errors;
		new_card(pduel, c.first, 0, 0, (cd.type & (TYPE_FUSION | TYPE_SYNCHRO | TYPE_XYZ | TYPE_LINK)) ? LOCATION_EXTRA : LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
		card* pcard = find_card(pduel, c.first);
		bool ok = pcard && global_is_table(L, c.first, true) && !global_is_table(L, cd.rule_code, false)
			&& pcard->get_code() == cd.rule_code && g_lua_errors == before;
		if(!ok) {
			std::printf("  does not play with its own script: %u %s\n", c.first, c.second.c_str());
			++not_own;
		}
		end_duel(pduel);
	}
	check(not_own == 0, "in a duel each Pre-Errata card runs its own script under the named card's name");

	{
		intptr_t pduel = new_duel();
		new_card(pduel, 16226796, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
		card* pcard = find_card(pduel, 16226796);
		effect* pe = pcard ? effect_with_code(pcard, EVENT_TO_GRAVE) : nullptr;
		check(pe && !(pe->flag[0] & EFFECT_FLAG_CARD_TARGET), "Night Assailant (Pre-Errata) returns a Flip monster without targeting");
		end_duel(pduel);
	}
	{
		intptr_t pduel = new_duel();
		new_card(pduel, 33900658, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
		card* pcard = find_card(pduel, 33900658);
		effect* pe = pcard ? effect_with_code(pcard, EVENT_PHASE + PHASE_STANDBY) : nullptr;
		check(pe && !(pe->flag[0] & EFFECT_FLAG_CARD_TARGET), "Clear World (Pre-Errata): the EARTH effect does not target");
		end_duel(pduel);
	}
	{
		// two Field Spells on the field (one each); the destroy target covers both, but only 1 is destroyed
		intptr_t pduel = new_duel();
		new_card(pduel, 25862691, 0, 0, LOCATION_EXTRA, 0, POS_FACEDOWN_DEFENSE);
		new_card(pduel, 295517, 0, 0, LOCATION_SZONE, 5, POS_FACEUP);  // A Legendary Ocean
		new_card(pduel, 295517, 1, 1, LOCATION_SZONE, 5, POS_FACEUP);
		bool ok = lua_check(pduel,
			"local info={} "
			"local dset=Duel.SetOperationInfo Duel.SetOperationInfo=function(ch,cat,g,n,...) if cat==CATEGORY_DESTROY then info.n=n end end "
			"local cards={Duel.GetFieldCard(0,LOCATION_FZONE,0),Duel.GetFieldCard(1,LOCATION_FZONE,0)} "
			"if not cards[1] or not cards[2] then return false end "
			"local e=Effect.CreateEffect(cards[1]) "
			"local ok=c25862691.destg(e,0,nil,0,0,nil,0,0,0) and c25862691.desfilter(cards[2]) "
			"c25862691.destg(e,0,nil,0,0,nil,0,0,1) Duel.SetOperationInfo=dset "
			"return ok and info.n==1 and Duel.GetFieldGroupCount(0,LOCATION_FZONE,LOCATION_FZONE)==2");
		check(ok, "Ancient Fairy Dragon (Pre-Errata) destroys 1 Field Spell Card");
		end_duel(pduel);
	}
	{
		// a face-down Dragon can be banished to Special Summon Red-Eyes Darkness Metal Dragon (Pre-Errata)
		intptr_t pduel = new_duel();
		new_card(pduel, 88264988, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
		new_card(pduel, 89631139, 0, 0, LOCATION_MZONE, 0, POS_FACEDOWN_DEFENSE);  // Blue-Eyes White Dragon
		bool ok = lua_check(pduel,
			"local d=Duel.GetFieldCard(0,LOCATION_MZONE,0) "
			"return d~=nil and d:IsFacedown() and c88264988.spfilter(d,1)");
		check(ok, "Red-Eyes Darkness Metal Dragon (Pre-Errata) can banish a face-down Dragon");
		end_duel(pduel);
	}

	check(g_lua_errors == 0, "no Lua errors");
	std::printf("%s\n", g_fail ? "FAILED" : "PASSED");
	return g_fail ? 1 : 0;
}
