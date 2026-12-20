// Checks that loading an anime (EDOPro) card does not change the helper functions that TDOANE card
// scripts use. The EDOPro libraries run inside EDO_ENV; anything they write into the real globals
// (Auxiliary, Duel, Card, Group, Effect, Debug, _G) can break TDOANE cards for the rest of the duel.
// Example: EDOPro's deprecated_functions.lua built its wrappers with load(), which runs in the real
// globals, so it replaced Auxiliary.IsCodeListed, nzatk, EnableSpiritReturn and 6 more with functions that
// only raise an error: about 280 TDOANE cards stopped working as soon as an anime card was in the duel.
// Build and run from the repository root:
//   g++ -O2 -std=c++17 -o tools/script_check/edo_isolation_test tools/script_check/edo_isolation_test.cpp
//       bin/release/libocgcore.a bin/release/liblua.a -Ilua/src -lsqlite3 && tools/script_check/edo_isolation_test
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>
#include <unordered_map>
#include <sqlite3.h>
#include "../../ocgcore/ocgapi.h"
#include "../../ocgcore/card_data.h"
#include "../../ocgcore/duel.h"
#include "../../ocgcore/interpreter.h"
#include "../../ocgcore/field.h"
#include "../../ocgcore/card.h"
#include "../../ocgcore/effect.h"
#include <dirent.h>
#include <fstream>
#include <sstream>
#include "lauxlib.h"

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
static uint32_t iso_read_card(uint32_t code, card_data* data) {
	auto it = g_cards.find(code);
	if(it == g_cards.end()) { data->clear(); return 0; }
	*data = it->second;
	return 0;
}
static uint32_t on_message(intptr_t pduel, uint32_t) {
	char buf[65536];
	get_log_message(pduel, buf);
	g_errors.push_back(buf);
	return 0;
}
static void load_db(const char* path, std::vector<uint32_t>* codes) {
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
		if(cd.type & TYPE_LINK) { cd.link_marker = cd.defense; cd.defense = 0; }
		uint32_t lv = (uint32_t)sqlite3_column_int64(st, 5);
		cd.level = lv & 0xff; cd.lscale = (lv >> 24) & 0xff; cd.rscale = (lv >> 16) & 0xff;
		cd.race = sqlite3_column_int(st, 6);
		cd.attribute = sqlite3_column_int(st, 7);
		g_cards[cd.code] = cd;
		if(codes) codes->push_back(cd.code);
	}
	sqlite3_finalize(st);
	sqlite3_close(db);
}
// runs Lua in the duel's state; returns the string the chunk returns, or the error
static std::string run_lua(intptr_t pduel, const char* code) {
	lua_State* L = ((duel*)pduel)->lua->lua_state;
	int top = lua_gettop(L);
	std::string out;
	if(luaL_loadstring(L, code) != LUA_OK || lua_pcall(L, 0, 1, 0) != LUA_OK)
		out = std::string("LUA ERROR: ") + lua_tostring(L, -1);
	else if(lua_isstring(L, -1))
		out = lua_tostring(L, -1);
	lua_settop(L, top);
	return out;
}

static const char* SNAPSHOT = R"(
EDO_TEST_SNAP={}
for _,tn in ipairs({"_G","Auxiliary","Duel","Card","Group","Effect","Debug"}) do
	local t=_G[tn]
	local s={}
	for k,v in pairs(t) do s[k]=v end
	EDO_TEST_SNAP[tn]=s
end
return "ok")";

// TDOANE helpers that anime cards must leave alone: changed (or newly added) functions in the real
// globals. New entries in _G and in the engine tables are allowed only when TDOANE did not have them.
static const char* COMPARE = R"(
-- Card methods are shared by both kinds of cards (c:Method() goes through the one Card table), so
-- EDOPro's proc_workaround.lua and utility.lua wrap these on purpose. The wrappers keep TDOANE's
-- results apart from their EDOPro fixes (for example IsAbleToHand is false for a card already in the
-- hand), and no TDOANE script uses Card.IsExactType.
EDO_TEST_ALLOWED={}
for _,n in ipairs({"GetTributeRequirement","IsAbleToDeck","IsAbleToExtra","IsAbleToGrave","IsAbleToHand",
	"IsAbleToRemove","IsCanBeXyzMaterial","IsExactType","IsRelateToEffect","RegisterEffect"}) do
	EDO_TEST_ALLOWED["Card."..n]=true
end
local out={}
for tn,s in pairs(EDO_TEST_SNAP) do
	local t=_G[tn]
	for k,v in pairs(s) do
		if tn~="_G" or type(v)=="function" or type(v)=="table" then
			local name=tn.."."..tostring(k)
			if t[k]~=v and k~="EDO_TEST_SNAP" and not EDO_TEST_ALLOWED[name] then out[#out+1]=name end
		end
	end
end
table.sort(out)
return table.concat(out,"\n"))";


static int g_fail = 0;
static void check(bool ok, const char* what) {
	std::printf("%s %s\n", ok ? "ok  " : "FAIL", what);
	if(!ok) ++g_fail;
}

// TDOANE helpers that EDOPro's deprecated_functions.lua used to overwrite in the real globals
static const char* HELPERS[] = { "IsCodeListed", "IsMaterialListCode", "IsMaterialListSetCard", "disfilter1",
	"nzatk", "nzdef", "EnableSpiritReturn", "SpiritReturnReg", "SpiritReturnOperation" };

// TDOANE card scripts that call one of HELPERS
static std::vector<uint32_t> helper_users() {
	std::vector<uint32_t> out;
	DIR* d = opendir("script");
	if(!d) return out;
	while(dirent* ent = readdir(d)) {
		std::string n = ent->d_name;
		if(n.size() < 6 || n[0] != 'c' || n.compare(n.size() - 4, 4, ".lua")) continue;
		std::ifstream in("script/" + n);
		std::stringstream ss;
		ss << in.rdbuf();
		std::string text = ss.str();
		for(const char* h : HELPERS) {
			if(text.find(std::string("aux.") + h) != std::string::npos ||
			   text.find(std::string("Auxiliary.") + h) != std::string::npos) {
				uint32_t code = (uint32_t)std::strtoul(n.c_str() + 1, nullptr, 10);
				if(code && g_cards.count(code)) out.push_back(code);
				break;
			}
		}
	}
	closedir(d);
	return out;
}

// Answers every prompt with the first possible answer and stops at the idle command or a chain choice.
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
		case PROCESSOR_SELECT_CARD: {
			uint8_t min = (uint8_t)(u.arg2 & 0xff);
			if(!min) min = 1;
			uint8_t resp[64] = { min };
			for(uint8_t i = 0; i < min; ++i) resp[i + 1] = i;
			set_responseb(pduel, resp);
			break;
		}
		case PROCESSOR_SELECT_PLACE: {
			uint8_t resp[3] = { (uint8_t)u.arg1, LOCATION_MZONE, 0 };
			uint32_t flag = (uint32_t)u.arg2;
			for(uint8_t s = 0; s < 5; ++s)
				if(!(flag & (1u << s))) { resp[2] = s; break; }
			set_responseb(pduel, resp);
			break;
		}
		case PROCESSOR_SELECT_POSITION: set_responsei(pduel, POS_FACEUP_ATTACK); break;
		case PROCESSOR_SELECT_YESNO:
		case PROCESSOR_SELECT_EFFECTYN: set_responsei(pduel, 1); break;
		case PROCESSOR_SELECT_OPTION: set_responsei(pduel, 0); break;
		default:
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

static constexpr uint32_t ROD = 7084129;          // "Magician's Rod": lists "Dark Magician"
static constexpr uint32_t KNIVES = 63391643;      // "Thousand Knives": lists "Dark Magician"
static constexpr uint32_t FILLER = 89631139;      // "Blue-Eyes White Dragon"
static constexpr uint32_t FLAIR = 42759961;       // "Clown Crew Flair", an anime (EDOPro) card

static intptr_t new_duel() {
	intptr_t pduel = create_duel(7);
	set_player_info(pduel, 0, 8000, 5, 1);
	set_player_info(pduel, 1, 8000, 5, 1);
	return pduel;
}

int main() {
	load_db("cards.cdb", nullptr);
	load_db("expansions/anime.cdb", nullptr);
	set_script_reader(reader);
	set_card_reader(iso_read_card);
	set_message_handler(on_message);

	// 1. Loading an anime card leaves TDOANE's globals alone
	{
		intptr_t pduel = new_duel();
		new_card(pduel, ROD, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
		check(run_lua(pduel, SNAPSHOT) == "ok", "snapshot of the TDOANE globals");
		new_card(pduel, FLAIR, 1, 1, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
		check(run_lua(pduel, "return tostring(EDO_ENV.__booted)") == "true", "the anime card booted the EDOPro libraries");
		std::string changed = run_lua(pduel, COMPARE);
		if(!changed.empty()) std::printf("changed after the anime card:\n%s\n", changed.c_str());
		check(changed.empty(), "no TDOANE function was replaced");
		std::string listed = run_lua(pduel, R"(
			local c=Duel.GetFieldGroup(0,LOCATION_DECK,0):GetFirst()
			return tostring(not not aux.IsCodeListed(c,46986414))..","..tostring(not not aux.IsCodeListed(c,89631139)))");
		if(listed != "true,false") std::printf("aux.IsCodeListed: %s\n", listed.c_str());
		check(listed == "true,false", "aux.IsCodeListed works after an anime card");
		std::string calls = run_lua(pduel, R"(
			local c=Duel.GetFieldGroup(0,LOCATION_DECK,0):GetFirst()
			local ok,err=pcall(function()
				aux.nzatk(c) aux.nzdef(c) aux.IsMaterialListCode(c,1) aux.IsMaterialListSetCard(c,1)
			end)
			return ok and "ok" or tostring(err))");
		if(calls != "ok") std::printf("helpers: %s\n", calls.c_str());
		check(calls == "ok", "aux.nzatk, nzdef, IsMaterialListCode and IsMaterialListSetCard work");
		for(auto& e : g_errors) std::printf("engine message: %s\n", e.c_str());
		check(g_errors.empty(), "no script errors");
		g_errors.clear();
		// every TDOANE card that uses those helpers still loads (EnableSpiritReturn runs in initial_effect)
		std::vector<uint32_t> users = helper_users();
		for(uint32_t code : users) new_card(pduel, code, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
		for(auto& e : g_errors) std::printf("engine message: %s\n", e.c_str());
		std::printf("     %zu TDOANE cards use the helpers\n", users.size());
		check(users.size() > 100 && g_errors.empty(), "all of them load after an anime card without errors");
		g_errors.clear();
		end_duel(pduel);
	}

	// 2. In a duel with an anime card: "Magician's Rod" adds a Spell/Trap that lists "Dark Magician"
	{
		intptr_t pduel = new_duel();
		field* f = ((duel*)pduel)->game_field;
		// first cards added are at the bottom of the Deck; the last ones are drawn first
		new_card(pduel, KNIVES, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
		for(int i = 0; i < 30; ++i) new_card(pduel, FILLER, 0, 0, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
		new_card(pduel, FLAIR, 1, 1, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
		for(int i = 0; i < 35; ++i) new_card(pduel, FILLER, 1, 1, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
		new_card(pduel, ROD, 0, 0, LOCATION_HAND, 0, POS_FACEDOWN_DEFENSE);
		start_duel(pduel, (4u << 16) | DUEL_PSEUDO_SHUFFLE); // Master Rule 4
		uint16_t t = run(pduel);
		check(t == PROCESSOR_SELECT_IDLECMD, "player 0 is in Main Phase 1");
		int idx = -1;
		for(size_t i = 0; i < f->core.summonable_cards.size(); ++i)
			if(f->core.summonable_cards[i]->data.code == ROD) idx = (int)i;
		check(idx >= 0, "Magician's Rod can be Normal Summoned");
		if(idx >= 0) {
			set_responsei(pduel, (idx << 16) | 0);
			t = run(pduel);
		}
		// pass the chain windows (the Summon itself can be responded to); Rod's optional trigger is
		// answered with yes and resolves on its own
		for(int pass = 0; pass < 6 && t == PROCESSOR_SELECT_CHAIN && !count(f->player[0].list_hand, KNIVES); ++pass) {
			int chain = -1;
			for(size_t i = 0; i < f->core.select_chains.size(); ++i)
				if(f->core.select_chains[i].triggering_effect->get_handler()->data.code == ROD) chain = (int)i;
			set_responsei(pduel, chain);
			t = run(pduel);
		}
		auto& p0 = f->player[0];
		check(count(p0.list_hand, KNIVES) == 1 && count(p0.list_main, KNIVES) == 0, "its search added Thousand Knives (it lists Dark Magician) from the Deck to the hand");
		for(auto& e : g_errors) std::printf("engine message: %s\n", e.c_str());
		check(g_errors.empty(), "no script errors in the duel");
		end_duel(pduel);
	}
	std::printf(g_fail ? "FAILED %d\n" : "PASSED\n", g_fail);
	return g_fail ? 1 : 0;
}
