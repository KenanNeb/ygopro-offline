// Shared pieces of the tests that play whole duels with the built-in computer opponent
// (tools/tests/duel_ai_test.cpp, tools/tests/story_duel_test.cpp): the card database and script readers,
// .ydk loading, and one duel between two computer players.
#ifndef DUEL_HARNESS_H
#define DUEL_HARNESS_H
#include <algorithm>
#include <cstdio>
#include <random>
#include <cctype>
#include <cstring>
#include <fstream>
#include <sstream>
#include <string>
#include <vector>
#include <unordered_map>
#include <sqlite3.h>
#include "../../ocgcore/ocgapi.h"
#include "../../ocgcore/duel.h"
#include "../../ocgcore/field.h"
#include "../../ocgcore/card.h"
#include "../../ocgcore/effect.h"
#include "../../gframe/duel_ai.h"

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
static std::vector<uint8_t> g_buf;
static int g_script_errors = 0;

static uint8_t* reader(const char* name, int* len) {
	std::string n(name);
	if(n.rfind("./script/", 0) == 0) n = n.substr(9);
	FILE* f = nullptr;
	for(const char* dir : { "script/", "expansions/script/" })
		if((f = std::fopen((dir + n).c_str(), "rb"))) break;
	if(!f) return nullptr;
	std::fseek(f, 0, SEEK_END); long sz = std::ftell(f); std::fseek(f, 0, SEEK_SET);
	g_buf.resize(sz + 1);
	*len = (int)std::fread(g_buf.data(), 1, sz, f);
	std::fclose(f);
	return g_buf.data();
}
static uint32_t ai_card_reader(uint32_t code, card_data* data) {
	auto it = g_cards.find(code);
	if(it == g_cards.end()) { data->clear(); return 0; }
	*data = it->second;
	return 0;
}
static bool g_verbose = false;
static uint32_t on_message(intptr_t pduel, uint32_t) {
	++g_script_errors;
	if(g_verbose) {
		char buf[1024];
		get_log_message(pduel, buf);
		std::printf("  script: %s\n", buf);
	}
	return 0;
}
static void load_db(const char* path) {
	sqlite3* db;
	if(sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nullptr) != SQLITE_OK) return;
	sqlite3_stmt* st;
	sqlite3_prepare_v2(db, "SELECT d.id,d.alias,d.setcode,d.type,d.atk,d.def,d.level,d.race,d.attribute,t.name FROM datas d LEFT JOIN texts t ON t.id = d.id", -1, &st, nullptr);
	while(sqlite3_step(st) == SQLITE_ROW) {
		card_data cd;
		cd.code = sqlite3_column_int(st, 0);
		cd.alias = sqlite3_column_int(st, 1);
		if(sqlite3_column_type(st, 2) == SQLITE_BLOB) {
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
		// same rule as the game (gframe/data_manager.cpp): an alias that is not an alternative artwork
		// is the card's duel name, and the card keeps its own script. Without this, an anime card such as
		// Swordstalker (Anime) ran the script of the card it names instead of its own.
		if(cd.code == 5405695 || (cd.alias && !(cd.type & TYPE_TOKEN) &&
		    (!(cd.alias < cd.code + CARD_ARTWORK_VERSIONS_OFFSET && cd.code < cd.alias + CARD_ARTWORK_VERSIONS_OFFSET)
		     || is_pre_errata(sqlite3_column_text(st, 9))))) {
			cd.rule_code = cd.alias;
			cd.alias = 0;
		}
		g_cards[cd.code] = cd;
	}
	sqlite3_finalize(st);
	sqlite3_close(db);
	// an alternative artwork shares the duel name of the card it is an artwork of
	for(auto& entry : g_cards) {
		auto& cd = entry.second;
		if(cd.rule_code || !cd.alias || (cd.type & TYPE_TOKEN))
			continue;
		auto it = g_cards.find(cd.alias);
		if(it != g_cards.end())
			cd.rule_code = it->second.rule_code;
	}
}

struct Deck {
	std::string name;
	std::vector<uint32_t> main, extra;
};
static bool load_ydk(const std::string& path, Deck& deck) {
	std::ifstream in(path);
	if(!in)
		return false;
	deck.name = path.substr(path.rfind('/') + 1);
	std::string line;
	int section = 0; // 0 main, 1 extra, 2 side
	while(std::getline(in, line)) {
		if(!line.empty() && line.back() == '\r')
			line.pop_back();
		if(line.empty())
			continue;
		if(line[0] == '#') {
			if(line.find("main") != std::string::npos) section = 0;
			else if(line.find("extra") != std::string::npos) section = 1;
			continue;
		}
		if(line[0] == '!') {
			section = 2;
			continue;
		}
		uint32_t code = (uint32_t)std::strtoul(line.c_str(), nullptr, 10);
		if(!code || !g_cards.count(code))
			continue;
		if(section == 0) deck.main.push_back(code);
		else if(section == 1) deck.extra.push_back(code);
	}
	return deck.main.size() >= 20;
}

static long g_answers = 0; static int g_turn = -1; static bool g_reported = false;
struct Result {
	int winner = -1;    // 0, 1, or 2 for a draw; -1 when the turn limit was reached
	bool locked = false; // the engine kept refusing answers or the duel stopped moving
	int turns = 0;
	int retries = 0;
	int reason = 0;      // of the win, as in MSG_WIN: 1 LP reached 0, 2 a player could not draw
	int repeats = 0;     // the most times in a row the same question was asked, each time with an accepted answer
	int deck_cut[2] = {}; // the most cards each player's Deck lost at once (to one chain, or between two)
};

// In the game the computer answers 4 questions a second. A card that keeps asking the same thing for longer than
// this many answers (25 seconds) looks frozen to the player, even if the engine gives up some time later.
static constexpr int SAME_QUESTION_LIMIT = 100;

static Result play(const Deck& d0, const Deck& d1, int level0, int level1, uint32_t seed) {
	Result res;
	g_answers = 0; g_turn = -1; g_reported = false;
	intptr_t pduel = create_duel(seed);
	field* f = ((duel*)pduel)->game_field;
	set_player_info(pduel, 0, 8000, 5, 1);
	set_player_info(pduel, 1, 8000, 5, 1);
	const Deck* decks[2] = { &d0, &d1 };
	std::mt19937 shuffle_rng(seed);
	for(int p = 0; p < 2; ++p) {
		// the server shuffles the Deck before handing it to the engine (gframe/single_duel.cpp)
		auto main = decks[p]->main;
		std::shuffle(main.begin(), main.end(), shuffle_rng);
		for(auto code : main) new_card(pduel, code, p, p, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
		for(auto code : decks[p]->extra) new_card(pduel, code, p, p, LOCATION_EXTRA, 0, POS_FACEDOWN_DEFENSE);
	}
	start_duel(pduel, 5u << 16);
	ygo::DuelAI ai[2] = { ygo::DuelAI(level0, seed * 2 + 1), ygo::DuelAI(level1, seed * 2 + 2) };
	static uint8_t msg[0x20000];
	std::vector<uint8_t> question;
	int retry = 0;
	int asker = 0;
	int repeats = 0;
	size_t deck_size[2] = { d0.main.size(), d1.main.size() };
	const int turn_limit = 80;
	for(long step = 0; step < 400000; ++step) {
		uint32_t r = process(pduel);
		int32_t len = get_message(pduel, msg);
		// the engine reports the end of the duel with MSG_WIN, in a buffer of its own,
		// and the server stops asking it
		if(len > 0 && msg[0] == MSG_WIN) {
			res.winner = msg[1];
			res.reason = msg[2];
		}
		if((r & PROCESSOR_WAITING) && f->core.current_chain.empty())
			for(int p = 0; p < 2; ++p) {
				size_t now = f->player[p].list_main.size();
				res.deck_cut[p] = std::max(res.deck_cut[p], (int)deck_size[p] - (int)now);
				deck_size[p] = now;
			}
		if(res.winner >= 0 || (r & PROCESSOR_END))
			break;
		if(len >= 7 && msg[0] == MSG_HINT && msg[1] == HINT_SELECTMSG) {
			uint32_t hint;
			std::memcpy(&hint, msg + 3, 4);
			ai[msg[2] & 1].NoteHint(hint);
		}
		res.turns = (int)f->infos.turn_id;
		if(res.turns > turn_limit)
			break;
		if(!(r & PROCESSOR_WAITING) || len <= 0)
			continue;
		if(msg[0] == MSG_RETRY) {
			++retry;
			++res.retries;
			if(retry > 60 || question.empty()) {
				res.locked = true;
				break;
			}
		} else if(ygo::DuelAI::IsSelectMessage(msg[0])) {
			repeats = (question.size() == (size_t)len && std::equal(question.begin(), question.end(), msg)) ? repeats + 1 : 1;
			res.repeats = std::max(res.repeats, repeats);
			++g_answers;
			if((int)f->infos.turn_id != g_turn) { g_turn = f->infos.turn_id; g_answers = 0; }
			if(g_answers > 600 && !g_reported) {
				g_reported = true;
				auto* re = f->core.reason_effect;
				std::printf("MANYANSWERS msg %d card %u turn %d deck %s seed %u levels %d %d\n", msg[0], re && re->get_handler() ? re->get_handler()->data.code : 0, g_turn, d0.name.c_str(), seed, level0, level1);
			}
			if(repeats == 20) {
				auto* re = f->core.reason_effect;
				uint32_t d[2] = {}; if(len >= 11) std::memcpy(d, msg + 3, 8);
				std::printf("REPEAT20 msg %d count %d card %u desc %u %u deck %s seed %u levels %d %d\n", msg[0], msg[2], re && re->get_handler() ? re->get_handler()->data.code : 0, d[0], d[1], d0.name.c_str(), seed, level0, level1);
			}
			if(repeats > SAME_QUESTION_LIMIT) {
				res.locked = true;
				break;
			}
			question.assign(msg, msg + len);
			retry = 0;
			asker = ((msg[0] == MSG_SELECT_SUM) ? msg[2] : msg[1]) & 1;
		} else
			continue;
		auto answer = ai[asker].Respond(pduel, question.data(), question.size(), retry);
		if(ai[asker].Stuck()) {
			res.locked = true;
			break;
		}
		uint8_t buf[SIZE_RETURN_VALUE] = {};
		std::memcpy(buf, answer.data(), std::min<size_t>(answer.size(), sizeof buf));
		set_responseb(pduel, buf);
	}
	if(res.winner < 0 && !res.locked && res.turns <= turn_limit && !(f->player[0].lp > 0 && f->player[1].lp > 0)) {
		// the duel ended without us seeing MSG_WIN in its own buffer
		res.winner = f->player[0].lp <= 0 ? (f->player[1].lp <= 0 ? 2 : 1) : 0;
	}
	if(g_verbose)
		std::printf("  duel seed %u: %d vs %d, winner %d, turns %d, lp %d/%d, attacks %d/%d, actions %d/%d, chains %d/%d\n", seed, level0, level1,
			res.winner, res.turns, f->player[0].lp, f->player[1].lp, ai[0].attacks, ai[1].attacks, ai[0].idle_actions, ai[1].idle_actions, ai[0].chains, ai[1].chains);
	end_duel(pduel);
	return res;
}


// Loads the card databases and hooks the engine up to the readers above. Run from the repository root.
static void init_engine() {
	load_db("cards.cdb");
	load_db("expansions/anime.cdb");
	set_script_reader(reader);
	set_card_reader(ai_card_reader);
	set_message_handler(on_message);
}

#endif
