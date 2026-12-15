// Glue between ocgcore (the duel rules engine) and JavaScript, for the WebAssembly build that
// the VR and AR front end in xr/ runs. Built by xr/core/build.sh with Emscripten.
//
// The engine asks for card scripts and card data while it runs, and it can't wait for a
// fetch, so the JavaScript side hands it both from memory: Module.readScript(name) returns the
// bytes of a script and Module.readCard(code) returns a card's data as 28 integers (see
// read_card below). Module.onCoreMessage(type, text) gets the engine's debug and error lines.
//
// Besides the engine's own C API (create_duel, process, get_message, ...), a few xr_* helpers
// read the engine's state directly, so a front end and a test can see what the engine is
// waiting for before full message parsing exists.
#include <cstring>
#include <emscripten/emscripten.h>
#include "ocgapi.h"
#include "card_data.h"
#include "duel.h"
#include "field.h"
#include "card.h"
#include "effect.h"

EM_JS(int, host_read_script, (const char* name, uint8_t* buf, int cap), {
	var s = "";
	for (var i = name; HEAPU8[i]; ++i) s += String.fromCharCode(HEAPU8[i]);
	var bytes = Module.readScript ? Module.readScript(s) : null;
	if (!bytes) return 0;
	if (bytes.length > cap) return -1;
	HEAPU8.set(bytes, buf);
	return bytes.length;
});

EM_JS(int, host_read_card, (uint32_t code, int32_t* out), {
	var d = Module.readCard ? Module.readCard(code >>> 0) : null;
	if (!d) return 0;
	var base = out >> 2;
	for (var i = 0; i < 28; ++i) HEAP32[base + i] = d[i] | 0;
	return 1;
});

EM_JS(void, host_message, (uint32_t type, const char* text), {
	var s = "";
	for (var i = text; HEAPU8[i]; ++i) s += String.fromCharCode(HEAPU8[i]);
	if (Module.onCoreMessage) Module.onCoreMessage(type >>> 0, s);
});

namespace {
constexpr int SCRIPT_CAP = 0x100000;
uint8_t script_buffer[SCRIPT_CAP + 1];
char log_buffer[1024];

uint8_t* read_script_cb(const char* name, int* len) {
	int n = host_read_script(name, script_buffer, SCRIPT_CAP);
	if (n <= 0) {
		*len = 0;
		return nullptr;
	}
	script_buffer[n] = 0;
	*len = n;
	return script_buffer;
}

// Card data comes in as 28 integers: code, alias, 16 setcodes, type, level, attribute, race,
// attack, defense, lscale, rscale, link_marker, rule_code. Level, scales and link markers are
// already split out the way the desktop client's DataManager does it.
uint32_t read_card_cb(uint32_t code, card_data* data) {
	int32_t v[28];
	data->clear();
	data->code = code;
	if (!host_read_card(code, v))
		return 0;
	data->alias = (uint32_t)v[1];
	for (int i = 0; i < SIZE_SETCODE; ++i)
		data->setcode[i] = (uint16_t)v[2 + i];
	data->type = (uint32_t)v[18];
	data->level = (uint32_t)v[19];
	data->attribute = (uint32_t)v[20];
	data->race = (uint32_t)v[21];
	data->attack = v[22];
	data->defense = v[23];
	data->lscale = (uint32_t)v[24];
	data->rscale = (uint32_t)v[25];
	data->link_marker = (uint32_t)v[26];
	data->rule_code = (uint32_t)v[27];
	return 0;
}

uint32_t message_cb(intptr_t pduel, uint32_t type) {
	get_log_message(pduel, log_buffer);
	host_message(type, log_buffer);
	return 0;
}

field* field_of(intptr_t pduel) {
	return ((duel*)pduel)->game_field;
}
} // namespace

extern "C" {

EMSCRIPTEN_KEEPALIVE void xr_init() {
	set_script_reader(read_script_cb);
	set_card_reader(read_card_cb);
	set_message_handler(message_cb);
}

// The processor type the engine waits on (PROCESSOR_SELECT_*), or -1 when it waits on nothing.
EMSCRIPTEN_KEEPALIVE int32_t xr_wait_type(intptr_t pduel) {
	field* f = field_of(pduel);
	if (f->core.units.empty())
		return -1;
	return f->core.units.begin()->type;
}

// The player the choice is for, as the engine keeps it on the choice it waits on.
EMSCRIPTEN_KEEPALIVE int32_t xr_wait_player(intptr_t pduel) {
	field* f = field_of(pduel);
	if (f->core.units.empty())
		return -1;
	return (int32_t)f->core.units.begin()->arg1 & 0xff;
}

// The first zone (0 to 4) of the player's Main Monster Zone or Spell & Trap Zone that a card
// can be put in, or -1.
EMSCRIPTEN_KEEPALIVE int32_t xr_free_zone(intptr_t pduel, int32_t player, int32_t location) {
	field* f = field_of(pduel);
	for (uint8_t s = 0; s < 5; ++s)
		if (f->is_location_useable((uint8_t)player, (uint32_t)location, s))
			return s;
	return -1;
}

// Writes the duel's state into out[0..15]: turn, phase, turn player, both players' LP, then
// how many cards can be Normal Summoned, Special Summoned, have their position changed, be set
// as monsters, be set as Spells/Traps, attack, how many effects can be activated, and whether
// Battle Phase, Main Phase 2 and End Phase can be entered.
EMSCRIPTEN_KEEPALIVE void xr_state(intptr_t pduel, int32_t* out) {
	field* f = field_of(pduel);
	out[0] = f->infos.turn_id;
	out[1] = f->infos.phase;
	out[2] = f->infos.turn_player;
	out[3] = f->player[0].lp;
	out[4] = f->player[1].lp;
	out[5] = (int32_t)f->core.summonable_cards.size();
	out[6] = (int32_t)f->core.spsummonable_cards.size();
	out[7] = (int32_t)f->core.repositionable_cards.size();
	out[8] = (int32_t)f->core.msetable_cards.size();
	out[9] = (int32_t)f->core.ssetable_cards.size();
	out[10] = (int32_t)f->core.attackable_cards.size();
	out[11] = (int32_t)f->core.select_chains.size();
	out[12] = f->core.to_bp;
	out[13] = f->core.to_m2;
	out[14] = f->core.to_ep;
	out[15] = 0;
}

// The cards of one player in one location, five integers each: card id (stable for the whole
// duel), code, sequence, position and the number of Xyz Materials under it. Empty Monster and
// Spell & Trap Zones are skipped. Returns how many cards were written.
EMSCRIPTEN_KEEPALIVE int32_t xr_cards(intptr_t pduel, int32_t player, int32_t location, int32_t* out, int32_t cap) {
	field* f = field_of(pduel);
	if (player < 0 || player > 1)
		return 0;
	auto& pl = f->player[player];
	const card_vector* list = nullptr;
	switch (location) {
	case LOCATION_DECK: list = &pl.list_main; break;
	case LOCATION_HAND: list = &pl.list_hand; break;
	case LOCATION_MZONE: list = &pl.list_mzone; break;
	case LOCATION_SZONE: list = &pl.list_szone; break;
	case LOCATION_GRAVE: list = &pl.list_grave; break;
	case LOCATION_REMOVED: list = &pl.list_remove; break;
	case LOCATION_EXTRA: list = &pl.list_extra; break;
	default: return 0;
	}
	int32_t n = 0;
	for (size_t i = 0; i < list->size() && n < cap; ++i) {
		card* pcard = (*list)[i];
		if (!pcard)
			continue;
		int32_t* o = out + n * 5;
		o[0] = (int32_t)(uint32_t)pcard->cardid;
		o[1] = (int32_t)pcard->data.code;
		o[2] = (int32_t)pcard->current.sequence;
		o[3] = (int32_t)pcard->current.position;
		o[4] = (int32_t)pcard->xyz_materials.size();
		++n;
	}
	return n;
}

// What the engine offers in the choice it waits on, four integers per entry: card id, code,
// a description (the effect's text id for activations, 0 otherwise) and 0. kind: 0 Normal
// Summon, 1 Special Summon, 2 change position, 3 set a monster, 4 set a Spell/Trap,
// 5 activate an effect (in the same order the engine numbers them), 6 attack.
EMSCRIPTEN_KEEPALIVE int32_t xr_list(intptr_t pduel, int32_t kind, int32_t* out, int32_t cap) {
	field* f = field_of(pduel);
	const card_vector* list = nullptr;
	switch (kind) {
	case 0: list = &f->core.summonable_cards; break;
	case 1: list = &f->core.spsummonable_cards; break;
	case 2: list = &f->core.repositionable_cards; break;
	case 3: list = &f->core.msetable_cards; break;
	case 4: list = &f->core.ssetable_cards; break;
	case 6: list = &f->core.attackable_cards; break;
	case 5: {
		int32_t n = 0;
		for (const auto& ch : f->core.select_chains) {
			if (n >= cap)
				break;
			card* pcard = ch.triggering_effect ? ch.triggering_effect->get_handler() : nullptr;
			int32_t* o = out + n * 4;
			o[0] = pcard ? (int32_t)(uint32_t)pcard->cardid : 0;
			o[1] = pcard ? (int32_t)pcard->data.code : 0;
			o[2] = (int32_t)ch.triggering_effect->description;
			o[3] = 0;
			++n;
		}
		return n;
	}
	default: return 0;
	}
	int32_t n = 0;
	for (card* pcard : *list) {
		if (n >= cap)
			break;
		int32_t* o = out + n * 4;
		o[0] = (int32_t)(uint32_t)pcard->cardid;
		o[1] = (int32_t)pcard->data.code;
		o[2] = 0;
		o[3] = 0;
		++n;
	}
	return n;
}

// The choice the engine waits on, as it keeps it: out[0] processor type (-1 for none),
// out[1..4] its arguments, then the sizes of the card lists it chooses from (select, unselect),
// of the effects it offers and of the options.
EMSCRIPTEN_KEEPALIVE void xr_wait_info(intptr_t pduel, int32_t* out) {
	field* f = field_of(pduel);
	std::memset(out, 0, 12 * sizeof(int32_t));
	if (f->core.units.empty()) {
		out[0] = -1;
		return;
	}
	const auto& u = *f->core.units.begin();
	out[0] = u.type;
	out[1] = (int32_t)u.arg1;
	out[2] = (int32_t)u.arg2;
	out[3] = (int32_t)u.arg3;
	out[4] = (int32_t)u.arg4;
	out[5] = (int32_t)f->core.select_cards.size();
	out[6] = (int32_t)f->core.unselect_cards.size();
	out[7] = (int32_t)f->core.select_chains.size();
	out[8] = (int32_t)f->core.select_options.size();
}

} // extern "C"
