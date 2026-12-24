#include "duel_ai.h"
#include <algorithm>
#include <cstring>
#include <functional>
#include <numeric>
#include <stack>
#include "../ocgcore/ocgapi.h"
#include "../ocgcore/common.h"
#include "../ocgcore/duel.h"
#include "../ocgcore/field.h"
#include "../ocgcore/card.h"
#include "../ocgcore/effect.h"

namespace ygo {

namespace {

// effect categories, as in script/constant.lua
constexpr uint64_t CAT_DESTROY = 0x1;
constexpr uint64_t CAT_REMOVE = 0x4;
constexpr uint64_t CAT_TOHAND = 0x8;
constexpr uint64_t CAT_TODECK = 0x10;
constexpr uint64_t CAT_TOGRAVE = 0x20;
constexpr uint64_t CAT_DECKDES = 0x40;
constexpr uint64_t CAT_SPECIAL_SUMMON = 0x200;
constexpr uint64_t CAT_TOKEN = 0x400;
constexpr uint64_t CAT_POSITION = 0x1000;
constexpr uint64_t CAT_CONTROL = 0x2000;
constexpr uint64_t CAT_DISABLE = 0x4000;
constexpr uint64_t CAT_DISABLE_SUMMON = 0x8000;
constexpr uint64_t CAT_DRAW = 0x10000;
constexpr uint64_t CAT_SEARCH = 0x20000;
constexpr uint64_t CAT_EQUIP = 0x40000;
constexpr uint64_t CAT_DAMAGE = 0x80000;
constexpr uint64_t CAT_RECOVER = 0x100000;
constexpr uint64_t CAT_ATKCHANGE = 0x200000;
constexpr uint64_t CAT_LEAVE_GRAVE = 0x4000000;
constexpr uint64_t CAT_GRAVE_SPSUMMON = 0x8000000;
constexpr uint64_t CAT_NEGATE = 0x10000000;
constexpr uint64_t CAT_FUSION_SUMMON = 0x40000000;

// effects that improve the own position by themselves
constexpr uint64_t CAT_GOOD = CAT_SPECIAL_SUMMON | CAT_TOKEN | CAT_DRAW | CAT_SEARCH | CAT_RECOVER | CAT_EQUIP
	| CAT_ATKCHANGE | CAT_LEAVE_GRAVE | CAT_GRAVE_SPSUMMON | CAT_FUSION_SUMMON | CAT_DAMAGE;
// effects that deal with the opponent's cards
constexpr uint64_t CAT_REMOVAL = CAT_DESTROY | CAT_REMOVE | CAT_TOHAND | CAT_TODECK | CAT_TOGRAVE | CAT_POSITION
	| CAT_CONTROL | CAT_DISABLE;
// effects worth keeping as an answer to the opponent
constexpr uint64_t CAT_ANSWER = CAT_NEGATE | CAT_DISABLE | CAT_DISABLE_SUMMON | CAT_DESTROY | CAT_REMOVE | CAT_TOHAND
	| CAT_TODECK | CAT_CONTROL | CAT_POSITION | CAT_TOGRAVE;

// HINT_SELECTMSG values (script/constant.lua, HINTMSG_*)
constexpr uint32_t HM_RELEASE = 500, HM_DISCARD = 501, HM_DESTROY = 502, HM_REMOVE = 503, HM_TOGRAVE = 504,
	HM_RTOHAND = 505, HM_ATOHAND = 506, HM_TODECK = 507, HM_SUMMON = 508, HM_SPSUMMON = 509, HM_SET = 510,
	HM_FMATERIAL = 511, HM_SMATERIAL = 512, HM_XMATERIAL = 513, HM_FACEUP = 514, HM_FACEDOWN = 515,
	HM_ATTACK = 516, HM_DEFENSE = 517, HM_EQUIP = 518, HM_REMOVEXYZ = 519, HM_CONTROL = 520, HM_DESREPLACE = 521,
	HM_TOFIELD = 527, HM_POSCHANGE = 528, HM_SELF = 529, HM_OPPO = 530, HM_TRIBUTE = 531, HM_DEATTACHFROM = 532,
	HM_LMATERIAL = 533, HM_ATTACKTARGET = 549, HM_DISABLE = 573;

// YESNO descriptions written by the engine during battle
constexpr uint32_t DESC_ATTACK_AGAIN = 30, DESC_DIRECT_ATTACK = 31;

// keys for the per-turn use counters
enum { KIND_ACT = 1, KIND_SPSUMMON, KIND_SUMMON, KIND_SET, KIND_REPOS, KIND_CHAIN };

uint32_t Read32(const uint8_t* p) {
	uint32_t v;
	std::memcpy(&v, p, sizeof v);
	return v;
}

int32_t CardAttack(card* pcard) {
	int32_t v = pcard->get_attack();
	return v < 0 ? 0 : v;
}

// the same check the engine uses for "select cards whose levels add up to exactly N"
bool SumCheckExact(const std::vector<uint32_t>& params, size_t index, int32_t acc, int32_t opmin) {
	if(acc == 0 || index == params.size())
		return false;
	int32_t o1, o2;
	field::get_sum_params(params[index], o1, o2);
	if(index == params.size() - 1)
		return (acc == o1 && acc + opmin > o1) || (o2 && acc == o2 && acc + opmin > o2);
	return (acc > o1 && SumCheckExact(params, index + 1, acc - o1, std::min(o1, opmin)))
		|| (o2 > 0 && acc > o2 && SumCheckExact(params, index + 1, acc - o2, std::min(o2, opmin)));
}

// the engine's test for "declare a card name" (playerop.cpp is_declarable)
bool Declarable(const card_data& cd, const std::vector<uint32_t>& opcode) {
	if(cd.alias || (cd.type & TYPE_TOKEN) || cd.rule_code)
		return false;
	std::stack<int64_t> st;
	auto pop2 = [&](int64_t& lhs, int64_t& rhs) {
		if(st.size() < 2)
			return false;
		rhs = st.top(); st.pop();
		lhs = st.top(); st.pop();
		return true;
	};
	for(auto op : opcode) {
		int64_t l, r;
		switch(op) {
		case OPCODE_ADD: if(pop2(l, r)) st.push(l + r); break;
		case OPCODE_SUB: if(pop2(l, r)) st.push(l - r); break;
		case OPCODE_MUL: if(pop2(l, r)) st.push(l * r); break;
		case OPCODE_DIV: if(pop2(l, r)) st.push(r != 0 ? l / r : 0); break;
		case OPCODE_AND: if(pop2(l, r)) st.push(l && r); break;
		case OPCODE_OR: if(pop2(l, r)) st.push(l || r); break;
		case OPCODE_NEG: if(!st.empty()) { l = st.top(); st.pop(); st.push(-l); } break;
		case OPCODE_NOT: if(!st.empty()) { l = st.top(); st.pop(); st.push(!l); } break;
		case OPCODE_ISCODE: if(!st.empty()) { l = st.top(); st.pop(); st.push(cd.code == (uint32_t)l); } break;
		case OPCODE_ISSETCARD: if(!st.empty()) { l = st.top(); st.pop(); st.push(cd.is_setcode((uint32_t)l)); } break;
		case OPCODE_ISTYPE: if(!st.empty()) { l = st.top(); st.pop(); st.push((cd.type & (uint32_t)l) != 0); } break;
		case OPCODE_ISRACE: if(!st.empty()) { l = st.top(); st.pop(); st.push((cd.race & (uint32_t)l) != 0); } break;
		case OPCODE_ISATTRIBUTE: if(!st.empty()) { l = st.top(); st.pop(); st.push((cd.attribute & (uint32_t)l) != 0); } break;
		default: st.push((int32_t)op); break;
		}
	}
	return st.size() == 1 && st.top() != 0;
}

}

DuelAI::DuelAI(int lv, uint32_t seed) : level(lv < AI_LEVEL_EASY ? AI_LEVEL_EASY : (lv > AI_LEVEL_HARD ? AI_LEVEL_HARD : lv)), rng(seed) {}

bool DuelAI::IsSelectMessage(uint8_t msg) {
	switch(msg) {
	case MSG_SELECT_BATTLECMD: case MSG_SELECT_IDLECMD: case MSG_SELECT_EFFECTYN: case MSG_SELECT_YESNO:
	case MSG_SELECT_OPTION: case MSG_SELECT_CARD: case MSG_SELECT_CHAIN: case MSG_SELECT_PLACE:
	case MSG_SELECT_POSITION: case MSG_SELECT_TRIBUTE: case MSG_SELECT_COUNTER: case MSG_SELECT_SUM:
	case MSG_SELECT_DISFIELD: case MSG_SORT_CARD: case MSG_SELECT_UNSELECT_CARD: case MSG_ROCK_PAPER_SCISSORS:
	case MSG_ANNOUNCE_RACE: case MSG_ANNOUNCE_ATTRIB: case MSG_ANNOUNCE_CARD: case MSG_ANNOUNCE_NUMBER:
		return true;
	default:
		return false;
	}
}

bool DuelAI::Chance(int percent) {
	return (int)(rng() % 100) < percent;
}
int DuelAI::Rand(int n) {
	return n <= 1 ? 0 : (int)(rng() % (uint32_t)n);
}
uint8_t DuelAI::HandChoice() {
	return (uint8_t)(Rand(3) + 1);
}
bool DuelAI::GoFirst() {
	if(level == AI_LEVEL_EASY)
		return Chance(50);
	return true;
}

void DuelAI::NewTurnCheck(const Ctx& c) {
	uint32_t t = c.f->infos.turn_id;
	if(t == turn_seen)
		return;
	turn_seen = t;
	idle_this_turn = 0;
	chains_this_turn = 0;
	battle_cmds_this_turn = 0;
	used_this_turn.clear();
	declined_attackers.clear();
}
int DuelAI::Used(int kind, const void* key) const {
	auto it = used_this_turn.find({ kind, key });
	return it == used_this_turn.end() ? 0 : it->second;
}
void DuelAI::Use(int kind, const void* key) {
	++used_this_turn[{ kind, key }];
}

std::vector<uint8_t> DuelAI::Int(int32_t v) const {
	std::vector<uint8_t> r(4);
	std::memcpy(r.data(), &v, 4);
	return r;
}

// ---------------------------------------------------------------- card knowledge

int DuelAI::AttackOf(card* pcard) const {
	if(!pcard)
		return 0;
	if(pcard->current.location == LOCATION_MZONE) {
		if(pcard->is_position(POS_FACEDOWN) && pcard->current.controler != self)
			return 1000; // unknown
		return CardAttack(pcard);
	}
	return pcard->data.attack < 0 ? 0 : pcard->data.attack;
}
int DuelAI::DefenseOf(card* pcard, bool) const {
	if(!pcard)
		return 0;
	if(pcard->data.type & TYPE_LINK)
		return 0;
	if(pcard->current.location == LOCATION_MZONE) {
		if(pcard->is_position(POS_FACEDOWN) && pcard->current.controler != self)
			return 1500; // unknown set monster: a typical defense
		int32_t v = pcard->get_defense();
		return v < 0 ? 0 : v;
	}
	return pcard->data.defense < 0 ? 0 : pcard->data.defense;
}
int DuelAI::Value(card* pcard) const {
	if(!pcard)
		return 0;
	if((pcard->current.location & LOCATION_ONFIELD) && pcard->is_position(POS_FACEDOWN) && pcard->current.controler != self)
		return pcard->current.location == LOCATION_MZONE ? 1300 : 1000;
	uint32_t type = pcard->data.type;
	if(type & TYPE_MONSTER) {
		int atk = AttackOf(pcard), def = DefenseOf(pcard, false);
		int v = std::max(atk, def * 3 / 4) + 100 + (int)(pcard->data.level & 0xff) * 20;
		if(type & TYPE_EFFECT)
			v += 300;
		if(type & TYPES_EXTRA_DECK)
			v += 500;
		if(type & TYPE_TOKEN)
			v /= 2;
		return v;
	}
	if(type & TYPE_TRAP)
		return 1100;
	if(type & TYPE_SPELL)
		return (type & (TYPE_FIELD | TYPE_CONTINUOUS | TYPE_EQUIP)) ? 1000 : 900;
	return 500;
}
int DuelAI::CountMonsters(const Ctx& c, int player) const {
	int n = 0;
	for(auto* pcard : c.f->player[player].list_mzone)
		if(pcard)
			++n;
	return n;
}
int DuelAI::CountOnField(const Ctx& c, int player) const {
	int n = CountMonsters(c, player);
	for(auto* pcard : c.f->player[player].list_szone)
		if(pcard)
			++n;
	return n;
}
int DuelAI::OppMaxAttack(const Ctx& c) const {
	int m = 0;
	for(auto* pcard : c.f->player[c.op].list_mzone)
		if(pcard)
			m = std::max(m, pcard->is_position(POS_FACEDOWN) ? 1500 : AttackOf(pcard));
	return m;
}
// > 0: the attack is worth it for the attacker's controller
int DuelAI::BattleGain(card* attacker, card* target) const {
	int atk = AttackOf(attacker);
	if(target->is_position(POS_FACEUP_ATTACK)) {
		int ta = AttackOf(target);
		if(atk > ta)
			return Value(target) + (atk - ta);
		if(atk == ta)
			return Value(target) - Value(attacker) - 1;
		return -Value(attacker) - (ta - atk);
	}
	int def = DefenseOf(target, true);
	if(atk > def)
		return Value(target);
	if(atk == def)
		return -1;
	return -(def - atk);
}
int DuelAI::BestTargetGain(const Ctx& c, card* attacker, card** best) const {
	int bg = -1000000;
	if(best)
		*best = nullptr;
	for(auto* t : c.f->player[c.op].list_mzone) {
		if(!t)
			continue;
		int g = BattleGain(attacker, t);
		if(g > bg) {
			bg = g;
			if(best)
				*best = t;
		}
	}
	return bg;
}
bool DuelAI::ShouldSet(const Ctx& c, card* pcard) const {
	uint32_t type = pcard->data.type;
	if(type & TYPE_FLIP)
		return true;
	if(CountMonsters(c, c.op) == 0)
		return false;
	int atk = pcard->data.attack < 0 ? 0 : pcard->data.attack;
	int def = pcard->data.defense < 0 ? 0 : pcard->data.defense;
	int opp = OppMaxAttack(c);
	if(atk > opp)
		return false;
	return def > atk || atk < opp;
}
int DuelAI::TributesNeeded(card* pcard) const {
	uint32_t lv = pcard->data.level & 0xff;
	if(lv >= 7)
		return 2;
	if(lv >= 5)
		return 1;
	return 0;
}
int DuelAI::CheapestTributeValue(const Ctx& c, int count) const {
	std::vector<int> v;
	for(auto* pcard : c.f->player[c.me].list_mzone)
		if(pcard)
			v.push_back(Value(pcard));
	std::sort(v.begin(), v.end());
	int s = 0;
	for(int i = 0; i < count && i < (int)v.size(); ++i)
		s += v[i];
	return s;
}

DuelAI::Intent DuelAI::IntentOfHint(uint32_t hint) const {
	switch(hint) {
	case HM_DESTROY: case HM_REMOVE: case HM_TOGRAVE: case HM_RTOHAND: case HM_TODECK: case HM_CONTROL:
	case HM_DISABLE: case HM_POSCHANGE: case HM_FACEDOWN: case HM_OPPO:
		return INTENT_HARM;
	case HM_RELEASE: case HM_DISCARD: case HM_FMATERIAL: case HM_SMATERIAL: case HM_XMATERIAL: case HM_REMOVEXYZ:
	case HM_DESREPLACE: case HM_TRIBUTE: case HM_DEATTACHFROM: case HM_LMATERIAL:
		return INTENT_COST;
	case HM_ATOHAND: case HM_SUMMON: case HM_SPSUMMON: case HM_SET: case HM_FACEUP: case HM_ATTACK: case HM_DEFENSE:
	case HM_EQUIP: case HM_TOFIELD: case HM_SELF:
		return INTENT_GAIN;
	default:
		return INTENT_UNKNOWN;
	}
}
// higher: pick first
int DuelAI::SelectScore(const Ctx& c, card* pcard, Intent intent) const {
	int v = Value(pcard);
	bool mine = pcard->current.controler == c.me;
	switch(intent) {
	case INTENT_HARM:
	case INTENT_COST:
		return mine ? -v : v;
	case INTENT_GAIN:
		return mine ? v : -v;
	default:
		if(!mine)
			return v;
		if(pcard->current.location & (LOCATION_DECK | LOCATION_GRAVE | LOCATION_REMOVED | LOCATION_EXTRA))
			return v; // usually "add / summon from there"
		return -v; // own hand or field: usually a cost
	}
}

// How many cards of our own Deck activating this effect takes away (drawn, sent or banished), at most.
// The engine cannot tell before the effect resolves: a category says what happens to cards, not whose
// they are or how many. "Sends cards to the GY" on the anime Final Attack Orders means both whole Decks,
// but looked to the computer like removal of the opponent's cards. So cards that take a big part of the
// Deck are listed here.
int DuelAI::OwnDeckLoss(const Ctx& c, card* handler, effect* peffect) const {
	const auto& deck = c.f->player[c.me].list_main;
	const int size = (int)deck.size();
	if(peffect->type & EFFECT_TYPE_ACTIVATE) {
		switch(handler->data.alias ? handler->data.alias : handler->data.code) {
		case 513000111: // Final Attack Orders (Anime): both Decks down to 3 cards
			return std::max(0, size - 3);
		case 511000381: // Wonder Cloud: banishes the Deck
		case 511000784: // Card of Desperation: sends the Deck to the GY
			return size;
		case 513000118: // Underworld Circle (Anime): banishes every monster in both Decks
			return (int)std::count_if(deck.begin(), deck.end(), [](card* pcard) { return (pcard->data.type & TYPE_MONSTER) != 0; });
		case 11110587: // That Grass Looks Greener: down to the size of the opponent's Deck
			return std::max(0, size - (int)c.f->player[c.op].list_main.size());
		case 35261759: // Pot of Desires: banishes 10, draws 2
		case 511001142: // Roll of Fate: draws and banishes up to 6 each
			return 12;
		case 110000114: // Full Armor Gravitation: the top 10
			return 10;
		default:
			break;
		}
	}
	// usually 1 to 3 cards
	return (peffect->category & (CAT_DRAW | CAT_DECKDES)) ? 3 : 0;
}
// A player who cannot draw loses the duel, so no effect is worth more than half of what is left of our Deck.
bool DuelAI::ThrowsDeckAway(const Ctx& c, card* handler, effect* peffect) const {
	return OwnDeckLoss(c, handler, peffect) * 2 > (int)c.f->player[c.me].list_main.size();
}

int DuelAI::EffectScoreIdle(const Ctx& c, card* handler, effect* peffect) const {
	uint64_t cat = peffect->category;
	uint32_t type = handler->data.type;
	bool set_card = (handler->current.location & LOCATION_SZONE) && handler->is_position(POS_FACEDOWN);
	bool reactive = (type & TYPE_TRAP) || (set_card && (type & TYPE_QUICKPLAY));
	int u = Used(KIND_ACT, peffect);
	if(u >= 2 || ThrowsDeckAway(c, handler, peffect))
		return 0;
	if(level == AI_LEVEL_EASY)
		return 10;
	if((cat & CAT_NEGATE) && !(cat & CAT_GOOD))
		return 0; // nothing to negate now
	if(level == AI_LEVEL_HARD && reactive && !(cat & CAT_GOOD))
		return 0; // keep it for the opponent's turn
	if((cat & CAT_REMOVAL) && !(cat & CAT_GOOD) && CountOnField(c, c.op) == 0)
		return 0; // nothing to hit
	int s = 50;
	if(cat & CAT_GOOD)
		s += 30;
	if(cat & CAT_DAMAGE)
		s += 10;
	if(handler->current.location == LOCATION_HAND && (type & TYPE_SPELL))
		s += 10;
	return s - u * 20;
}

int DuelAI::EffectScoreChain(const Ctx& c, card*, effect* peffect, uint32_t) const {
	uint64_t cat = peffect->category;
	auto& core = c.f->core;
	bool trigger = (peffect->type & (EFFECT_TYPE_TRIGGER_O | EFFECT_TYPE_TRIGGER_F)) != 0;
	bool last_op = !core.current_chain.empty() && core.current_chain.back().triggering_player != c.me;
	bool last_me = !core.current_chain.empty() && core.current_chain.back().triggering_player == c.me;
	bool opp_attacking = core.attacker && core.attacker->current.controler != c.me;
	bool my_turn = c.f->infos.turn_player == c.me;
	int u = Used(KIND_CHAIN, peffect);
	if(u >= 3)
		return 0;
	if(level == AI_LEVEL_EASY)
		return 0; // decided by chance in Chain()
	if(trigger)
		return 60 - u * 20;
	if(last_me)
		return 0; // do not answer our own effects
	if(level == AI_LEVEL_MEDIUM) {
		if(last_op || (opp_attacking && core.current_chain.empty()))
			return 45;
		if(!my_turn && c.f->infos.phase == PHASE_END && core.current_chain.empty())
			return 40;
		return 0;
	}
	const bool opp_has_cards = CountOnField(c, c.op) > 0;
	if(last_op && (cat & CAT_ANSWER))
		return 80;
	if(opp_attacking && core.current_chain.empty()
	   && (cat == 0 || (cat & (CAT_DESTROY | CAT_REMOVE | CAT_POSITION | CAT_TOHAND | CAT_TODECK | CAT_DISABLE | CAT_NEGATE
	                           | CAT_ATKCHANGE | CAT_CONTROL | CAT_DAMAGE))))
		return 70;
	// the opponent just did something (a Summon, a card played) and this effect can punish it
	if(!my_turn && core.current_chain.empty() && opp_has_cards
	   && (cat & (CAT_DESTROY | CAT_REMOVE | CAT_TOHAND | CAT_TODECK | CAT_CONTROL | CAT_DISABLE_SUMMON | CAT_NEGATE)))
		return 60;
	if(!my_turn && c.f->infos.phase == PHASE_END && core.current_chain.empty()
	   && (cat & (CAT_GOOD | CAT_DESTROY | CAT_REMOVE | CAT_TOHAND)))
		return 40;
	if(my_turn && core.current_chain.empty() && (cat & (CAT_SPECIAL_SUMMON | CAT_DRAW | CAT_SEARCH | CAT_TOKEN))
	   && (c.f->infos.phase == PHASE_MAIN1 || c.f->infos.phase == PHASE_MAIN2))
		return 30;
	return 0;
}

// ---------------------------------------------------------------- answers

std::vector<uint8_t> DuelAI::Respond(intptr_t pduel, const uint8_t* msg, size_t len, int retry) {
	Ctx c;
	c.pd = reinterpret_cast<duel*>(pduel);
	c.f = c.pd->game_field;
	uint8_t type = msg[0];
	c.me = ((type == MSG_SELECT_SUM) ? msg[2] : msg[1]) & 1;
	c.op = 1 - c.me;
	self = c.me;
	NewTurnCheck(c);
	if(retry == 0) {
		// a hint belongs to the next question; "select / unselect" asks the same question again and again
		if(last_hint || !(type == MSG_SELECT_UNSELECT_CARD && last_type == MSG_SELECT_UNSELECT_CARD))
			question_hint = last_hint;
		last_hint = 0;
	}
	last_type = type;
	if(type != MSG_SELECT_OPTION)
		command_step = 0;
	if(retry > 40)
		stuck = true;
	switch(type) {
	case MSG_SELECT_BATTLECMD: return Battle(c, retry);
	case MSG_SELECT_IDLECMD: return Idle(c, retry);
	case MSG_SELECT_EFFECTYN: return YesNo(c, Read32(msg + 6), true, retry);
	case MSG_SELECT_YESNO: return YesNo(c, Read32(msg + 2), false, retry);
	case MSG_SELECT_OPTION: return Option(msg, len, retry);
	case MSG_SELECT_CARD: return SelectCard(c, msg, retry);
	case MSG_SELECT_UNSELECT_CARD: return SelectUnselect(c, msg, retry);
	case MSG_SELECT_CHAIN: return Chain(c, msg, retry);
	case MSG_SELECT_PLACE: return SelectPlace(c, msg, false, retry);
	case MSG_SELECT_DISFIELD: return SelectPlace(c, msg, true, retry);
	case MSG_SELECT_POSITION: return SelectPosition(c, msg, retry);
	case MSG_SELECT_TRIBUTE: return SelectTribute(c, msg, retry);
	case MSG_SELECT_COUNTER: return SelectCounter(c, msg, retry);
	case MSG_SELECT_SUM: return SelectSum(c, msg, retry);
	case MSG_SORT_CARD: return { 0xff };
	case MSG_ROCK_PAPER_SCISSORS: return Int(Rand(3) + 1);
	case MSG_ANNOUNCE_RACE: return AnnounceRace(c, msg, false, retry);
	case MSG_ANNOUNCE_ATTRIB: return AnnounceRace(c, msg, true, retry);
	case MSG_ANNOUNCE_CARD: return AnnounceCard(c, msg, retry);
	case MSG_ANNOUNCE_NUMBER: return AnnounceNumber(c, msg, retry);
	default: return Int(0);
	}
}

std::vector<uint8_t> DuelAI::Idle(const Ctx& c, int retry) {
	auto& core = c.f->core;
	if(retry == 0)
		refused_idle.clear();
	else if(last_idle_answer >= 0)
		refused_idle.insert(last_idle_answer);
	++idle_this_turn;
	++idle_actions;
	const bool can_bp = c.f->infos.phase == PHASE_MAIN1 && core.to_bp;
	const bool can_ep = core.to_ep != 0;
	struct Cand { int t, s, score; const void* key; int kind; };
	std::vector<Cand> cands;
	auto add = [&](int t, int s, int score, const void* key, int kind) {
		if(score <= 0 || refused_idle.count((s << 16) | t))
			return;
		cands.push_back({ t, s, score, key, kind });
	};
	auto finish = [&]() -> std::vector<uint8_t> {
		bool attackers = false;
		for(auto* pcard : c.f->player[c.me].list_mzone)
			if(pcard && pcard->is_position(POS_FACEUP_ATTACK))
				attackers = true;
		int ans = -1;
		if(can_bp && (attackers || !can_ep) && !refused_idle.count(6))
			ans = 6;
		else if(can_ep && !refused_idle.count(7))
			ans = 7;
		else if(can_bp && !refused_idle.count(6))
			ans = 6;
		if(ans < 0) {
			// no way to end the phase: take any action the engine offers
			if(!core.summonable_cards.empty()) ans = 0;
			else if(!core.spsummonable_cards.empty()) ans = 1;
			else if(!core.repositionable_cards.empty()) ans = 2;
			else if(!core.msetable_cards.empty()) ans = 3;
			else if(!core.ssetable_cards.empty()) ans = 4;
			else ans = 5;
		}
		last_idle_answer = ans;
		return Int(ans);
	};
	if(idle_this_turn > 40 || retry > 6)
		return finish();

	const int opp_monsters = CountMonsters(c, c.op);
	const int opp_atk = OppMaxAttack(c);
	const bool easy = level == AI_LEVEL_EASY;
	const bool hard = level == AI_LEVEL_HARD;

	// 5: activate
	for(int i = 0; i < (int)core.select_chains.size(); ++i) {
		effect* pe = core.select_chains[i].triggering_effect;
		card* h = pe->get_handler();
		add(5, i, EffectScoreIdle(c, h, pe), pe, KIND_ACT);
	}
	// 0: normal summon, 3: set monster
	for(int i = 0; i < (int)core.summonable_cards.size(); ++i) {
		card* pcard = core.summonable_cards[i];
		int score = 40 + Value(pcard) / 100;
		// hard keeps weak monsters face-down instead of showing them in Attack Position
		if(hard && ShouldSet(c, pcard) && std::find(core.msetable_cards.begin(), core.msetable_cards.end(), pcard) != core.msetable_cards.end())
			score = 0;
		int trib = TributesNeeded(pcard);
		if(hard && trib > 0 && Value(pcard) <= CheapestTributeValue(c, trib) + 200)
			score = 0;
		if(easy)
			score = 10;
		add(0, i, score, pcard, KIND_SUMMON);
	}
	for(int i = 0; i < (int)core.msetable_cards.size(); ++i) {
		card* pcard = core.msetable_cards[i];
		int score = 0;
		if(easy)
			score = 10;
		else if(!hard)
			score = (pcard->data.type & TYPE_FLIP) ? 35 : 5; // medium summons face-up when it can
		else if(ShouldSet(c, pcard)) {
			score = 35 + Value(pcard) / 100;
			int trib = TributesNeeded(pcard);
			if(hard && trib > 0 && Value(pcard) <= CheapestTributeValue(c, trib) + 200)
				score = 0;
		}
		add(3, i, score, pcard, KIND_SUMMON);
	}
	// 1: special summon
	for(int i = 0; i < (int)core.spsummonable_cards.size(); ++i) {
		card* pcard = core.spsummonable_cards[i];
		if(Used(KIND_SPSUMMON, pcard) >= 2)
			continue;
		add(1, i, easy ? 10 : 45 + Value(pcard) / 100, pcard, KIND_SPSUMMON);
	}
	// 2: change position / flip summon
	for(int i = 0; i < (int)core.repositionable_cards.size(); ++i) {
		card* pcard = core.repositionable_cards[i];
		if(Used(KIND_REPOS, pcard) >= 1)
			continue;
		int score = 0;
		int atk = CardAttack(pcard), def = pcard->get_defense();
		if(easy)
			score = Chance(30) ? 10 : 0;
		else if(pcard->is_position(POS_FACEDOWN))
			score = (atk >= opp_atk || opp_monsters == 0 || (pcard->data.type & TYPE_FLIP)) ? 30 : 0;
		else if(pcard->is_position(POS_ATTACK))
			score = (opp_monsters > 0 && atk < opp_atk && def > atk) ? 25 : 0;
		else
			score = ((atk > opp_atk || opp_monsters == 0) && atk >= def) ? 25 : 0;
		add(2, i, score, pcard, KIND_REPOS);
	}
	// 4: set spell / trap
	for(int i = 0; i < (int)core.ssetable_cards.size(); ++i) {
		card* pcard = core.ssetable_cards[i];
		uint32_t type = pcard->data.type;
		int score = 0;
		if(easy)
			score = Chance(50) ? 10 : 0;
		else if((type & TYPE_TRAP) || (type & TYPE_QUICKPLAY))
			score = 20;
		add(4, i, score, pcard, KIND_SET);
	}

	if(cands.empty())
		return finish();
	if(easy) {
		if(Chance(35))
			return finish();
		auto& pick = cands[Rand((int)cands.size())];
		Use(pick.kind, pick.key);
		last_idle_answer = (pick.s << 16) | pick.t;
		return Int(last_idle_answer);
	}
	if(level == AI_LEVEL_MEDIUM && Chance(15))
		return finish();
	auto best = std::max_element(cands.begin(), cands.end(), [](const Cand& a, const Cand& b) { return a.score < b.score; });
	Use(best->kind, best->key);
	last_idle_answer = (best->s << 16) | best->t;
	return Int(last_idle_answer);
}

std::vector<uint8_t> DuelAI::Battle(const Ctx& c, int retry) {
	auto& core = c.f->core;
	++battle_cmds_this_turn;
	forced_attack = false;
	if(retry > 0) {
		// the engine refused the last answer: walk through every legal answer
		std::vector<int> legal;
		if(core.to_m2) legal.push_back(2);
		if(core.to_ep) legal.push_back(3);
		for(int i = 0; i < (int)core.attackable_cards.size(); ++i) legal.push_back((i << 16) | 1);
		for(int i = 0; i < (int)core.select_chains.size(); ++i) legal.push_back(i << 16);
		if(legal.empty())
			return Int(3);
		return Int(legal[(retry - 1) % legal.size()]);
	}
	auto finish = [&]() -> std::vector<uint8_t> {
		bool main2_worth = !c.f->player[c.me].list_hand.empty();
		if(core.to_m2 && (main2_worth || !core.to_ep))
			return Int(2);
		if(core.to_ep)
			return Int(3);
		// An effect says that a monster must attack (Interrupted Kaiju Slumber, the anime Golden Castle of
		// Stromberg, ...), so the engine offers no way out of the Battle Phase before it does. Attack where it
		// costs the least, and keep to it: SelectCard may not take this attack back, or the engine asks the same
		// question again, for ever.
		if(!core.attackable_cards.empty()) {
			int pick = -1, pick_gain = 0;
			for(int i = 0; i < (int)core.attackable_cards.size(); ++i) {
				card* a = core.attackable_cards[i];
				if(!a->is_affected_by_effect(EFFECT_MUST_ATTACK))
					continue;
				int gain = BestTargetGain(c, a, nullptr);
				if(a->direct_attackable)
					gain = std::max(gain, AttackOf(a));
				if(pick < 0 || gain > pick_gain) {
					pick = i;
					pick_gain = gain;
				}
			}
			forced_attack = true;
			return Int((std::max(pick, 0) << 16) | 1);
		}
		return Int(0);
	};
	if(battle_cmds_this_turn > 30)
		return finish();
	const bool opp_empty = CountMonsters(c, c.op) == 0;
	int best = -1, best_gain = 0;
	for(int i = 0; i < (int)core.attackable_cards.size(); ++i) {
		card* a = core.attackable_cards[i];
		if(declined_attackers.count(a))
			continue;
		int gain;
		if(opp_empty)
			gain = AttackOf(a) + 500;
		else {
			gain = BestTargetGain(c, a, nullptr);
			if(a->direct_attackable)
				gain = std::max(gain, AttackOf(a));
		}
		if(level == AI_LEVEL_EASY) {
			if(Chance(70)) {
				best = i;
				break;
			}
			declined_attackers.insert(a);
			continue;
		}
		bool ok = (level == AI_LEVEL_HARD) ? gain > 0 : gain >= 0;
		if(!ok) {
			declined_attackers.insert(a);
			continue;
		}
		if(best < 0 || gain > best_gain || (gain == best_gain && AttackOf(a) > AttackOf(core.attackable_cards[best]))) {
			best = i;
			best_gain = gain;
		}
	}
	if(best < 0)
		return finish();
	++attacks;
	return Int((best << 16) | 1);
}

std::vector<uint8_t> DuelAI::Chain(const Ctx& c, const uint8_t*, int retry) {
	auto& core = c.f->core;
	auto& sel = core.select_chains;
	for(int i = 0; i < (int)sel.size(); ++i)
		if(sel[i].flag & CHAIN_FORCED)
			return Int(i);
	if(retry > 0 || sel.empty() || chains_this_turn > 25)
		return Int(-1);
	int best = -1, best_score = 0;
	for(int i = 0; i < (int)sel.size(); ++i) {
		effect* pe = sel[i].triggering_effect;
		int score;
		if(ThrowsDeckAway(c, pe->get_handler(), pe))
			score = 0;
		else if(level == AI_LEVEL_EASY) {
			bool trigger = (pe->type & (EFFECT_TYPE_TRIGGER_O | EFFECT_TYPE_TRIGGER_F)) != 0;
			score = (Used(KIND_CHAIN, pe) < 2 && Chance(trigger ? 60 : 20)) ? 50 : 0;
		} else
			score = EffectScoreChain(c, pe->get_handler(), pe, sel[i].flag);
		if(score > best_score) {
			best = i;
			best_score = score;
		}
	}
	if(best < 0)
		return Int(-1);
	Use(KIND_CHAIN, sel[best].triggering_effect);
	++chains_this_turn;
	++chains;
	return Int(best);
}

std::vector<uint8_t> DuelAI::YesNo(const Ctx& c, uint32_t desc, bool effect_yn, int retry) {
	bool yes = true;
	if(level == AI_LEVEL_EASY)
		yes = Chance(effect_yn ? 70 : 60);
	else if(!effect_yn && desc == DESC_DIRECT_ATTACK && c.f->core.attacker) {
		card* a = c.f->core.attacker;
		yes = level == AI_LEVEL_MEDIUM || AttackOf(a) >= BestTargetGain(c, a, nullptr);
	} else if(!effect_yn && desc == DESC_ATTACK_AGAIN)
		yes = true;
	if(retry % 2)
		yes = !yes;
	return Int(yes ? 1 : 0);
}

// Enemy Controller (Anime) is played like a game pad: its script shows the 8 buttons and asks again and again
// until the last ones pressed are one of the two commands in the card's text. Always taking the first option
// never ends that, and random buttons take thousands of answers, so the computer enters a whole command.
std::vector<uint8_t> DuelAI::Command(const uint8_t* msg, int retry) {
	constexpr uint32_t ENEMY_CONTROLLER = 511000604;
	constexpr int BUTTONS = 8;
	// aux.Stringid(code, 0) as TDOANE scripts and EDOPro scripts write it, cut to the engine's 32 bits
	const uint32_t first = Read32(msg + 3);
	if(retry > 0 || msg[2] != BUTTONS || (first != ENEMY_CONTROLLER * 16u && first != ENEMY_CONTROLLER << 20))
		return {};
	for(int i = 1; i < BUTTONS; ++i)
		if(Read32(msg + 3 + 4 * i) != first + i)
			return {};
	static const std::vector<int> DESTROY = { 0, 1, 2, 3, 4 }; // Up, Left, Down, Right, A
	static const std::vector<int> TRIBUTE = { 1, 3, 4, 5 };    // Left, Right, A, B
	if(command_step == 0)
		command_tribute = level == AI_LEVEL_EASY && Chance(50);
	const auto& command = command_tribute ? TRIBUTE : DESTROY;
	const int button = command[command_step];
	command_step = (command_step + 1) % (int)command.size();
	return Int(button);
}

std::vector<uint8_t> DuelAI::Option(const uint8_t* msg, size_t, int retry) {
	int count = msg[2];
	if(count <= 0)
		return Int(0);
	auto command = Command(msg, retry);
	if(!command.empty())
		return command;
	int pick = (level == AI_LEVEL_EASY) ? Rand(count) : 0;
	return Int((pick + retry) % count);
}

std::vector<uint8_t> DuelAI::SelectCard(const Ctx& c, const uint8_t* msg, int retry) {
	auto& core = c.f->core;
	auto& sel = core.select_cards;
	int cancelable = msg[2], mn = msg[3], mx = msg[4];
	int n = (int)sel.size();
	if(n == 0)
		return cancelable ? Int(-1) : std::vector<uint8_t>{ 0 };
	if(mx > n)
		mx = n;
	if(mn > mx)
		mn = mx;
	if(retry > 0) {
		if(retry >= 4 && cancelable)
			return Int(-1);
		int k = (retry >= 2 && mn == 0) ? 1 : mn;
		if(k > n)
			k = n;
		std::vector<uint8_t> r{ (uint8_t)k };
		for(int i = 0; i < k; ++i)
			r.push_back((uint8_t)((i + retry) % n));
		return r;
	}
	// attack target: always one card. A question for more cards during a battle belongs to an effect (materials of
	// an Xyz Summon, for example), and one card is no answer to it.
	card* attacker = core.attacker;
	bool target_select = attacker && mn <= 1 && (question_hint == HM_ATTACKTARGET
		|| (c.f->infos.phase & (PHASE_BATTLE_START | PHASE_BATTLE_STEP)));
	if(target_select) {
		for(auto* pcard : sel)
			if(pcard->current.location != LOCATION_MZONE || pcard->current.controler == attacker->current.controler)
				target_select = false;
	}
	if(target_select) {
		bool mine = attacker->current.controler == c.me;
		int best = 0, bg = 0;
		for(int i = 0; i < n; ++i) {
			int g = BattleGain(attacker, sel[i]);
			if(!mine)
				g = -g; // the opponent picks for our attacker... or we pick for theirs
			if(i == 0 || g > bg) {
				best = i;
				bg = g;
			}
		}
		if(level == AI_LEVEL_EASY)
			best = Rand(n);
		else if(mine && cancelable && bg < 0 && level == AI_LEVEL_HARD && !forced_attack) {
			declined_attackers.insert(attacker);
			return Int(-1);
		}
		return { 1, (uint8_t)best };
	}
	Intent intent = IntentOfHint(question_hint);
	std::vector<int> idx(n), score(n);
	std::iota(idx.begin(), idx.end(), 0);
	for(int i = 0; i < n; ++i)
		score[i] = SelectScore(c, sel[i], intent);
	if(level == AI_LEVEL_EASY)
		std::shuffle(idx.begin(), idx.end(), rng);
	else
		std::stable_sort(idx.begin(), idx.end(), [&](int a, int b) { return score[a] > score[b]; });
	int k;
	if(level == AI_LEVEL_EASY)
		k = mn + Rand(mx - mn + 1);
	else if(intent == INTENT_COST)
		k = mn;
	else if(intent == INTENT_HARM || intent == INTENT_GAIN)
		k = mx;
	else {
		k = 0;
		for(int i = 0; i < n; ++i)
			if(score[i] > 0)
				++k;
		k = std::max(mn, std::min(mx, k));
	}
	if(k == 0 && mn == 0 && cancelable && intent != INTENT_COST && level != AI_LEVEL_EASY)
		k = std::min(1, mx);
	std::vector<uint8_t> r{ (uint8_t)k };
	for(int i = 0; i < k; ++i)
		r.push_back((uint8_t)idx[i]);
	return r;
}

std::vector<uint8_t> DuelAI::SelectUnselect(const Ctx& c, const uint8_t* msg, int retry) {
	auto& core = c.f->core;
	int finishable = msg[2], cancelable = msg[3], mx = msg[5];
	auto& sel = core.select_cards;
	int chosen = (int)core.unselect_cards.size();
	Intent intent = IntentOfHint(question_hint);
	if(retry >= 3 && (finishable || cancelable))
		return Int(-1);
	if(finishable && (intent == INTENT_COST || chosen >= mx || sel.empty()))
		return Int(-1);
	if(sel.empty()) {
		if(finishable || cancelable)
			return Int(-1);
		return { 1, 0 }; // nothing left to add: take back the first chosen card
	}
	int n = (int)sel.size();
	if(retry > 0)
		return { 1, (uint8_t)(retry % n) };
	int best = 0, bs = 0;
	for(int i = 0; i < n; ++i) {
		int s = SelectScore(c, sel[i], intent);
		if(i == 0 || s > bs) {
			best = i;
			bs = s;
		}
	}
	if(level == AI_LEVEL_EASY)
		best = Rand(n);
	else if(intent == INTENT_UNKNOWN && finishable && bs <= 0)
		return Int(-1);
	return { 1, (uint8_t)best };
}

std::vector<uint8_t> DuelAI::SelectTribute(const Ctx& c, const uint8_t* msg, int retry) {
	auto& sel = c.f->core.select_cards;
	int cancelable = msg[2], mn = msg[3], mx = msg[4];
	int n = (int)sel.size();
	if(n == 0)
		return cancelable ? Int(-1) : std::vector<uint8_t>{ 0 };
	std::vector<int> idx(n);
	std::iota(idx.begin(), idx.end(), 0);
	if(level == AI_LEVEL_EASY || retry > 0)
		std::shuffle(idx.begin(), idx.end(), rng);
	else
		std::stable_sort(idx.begin(), idx.end(), [&](int a, int b) { return SelectScore(c, sel[a], INTENT_COST) > SelectScore(c, sel[b], INTENT_COST); });
	std::vector<uint8_t> r{ 0 };
	int total = 0;
	for(int i : idx) {
		if(total >= mn || (int)r[0] >= mx)
			break;
		r.push_back((uint8_t)i);
		++r[0];
		total += sel[i]->release_param;
	}
	return r;
}

std::vector<uint8_t> DuelAI::SelectPlace(const Ctx& c, const uint8_t* msg, bool disfield, int retry) {
	int count = msg[2];
	uint32_t flag = Read32(msg + 3);
	int need = std::max(1, count);
	// bit order of preference
	static const int own_m[] = { 2, 1, 3, 0, 4, 5, 6 };
	static const int own_s[] = { 2, 1, 3, 0, 4, 5, 6, 7 };
	std::vector<int> mz, sz, omz, osz;
	for(int s : own_m) mz.push_back(s);
	for(int s : own_s) sz.push_back(s + 8);
	for(int s : own_m) omz.push_back(s + 16);
	for(int s : own_s) osz.push_back(s + 24);
	if(level == AI_LEVEL_EASY) {
		std::shuffle(mz.begin(), mz.end(), rng);
		std::shuffle(sz.begin(), sz.end(), rng);
	}
	std::vector<int> order;
	if(disfield) {
		// close the opponent's zones that hold their best cards
		std::vector<std::pair<int, int>> occupied;
		for(int b : omz) {
			card* pcard = c.f->player[c.op].list_mzone[b - 16 < (int)c.f->player[c.op].list_mzone.size() ? b - 16 : 0];
			if(b - 16 < (int)c.f->player[c.op].list_mzone.size() && pcard)
				occupied.push_back({ -Value(pcard), b });
		}
		std::sort(occupied.begin(), occupied.end());
		for(auto& o : occupied) order.push_back(o.second);
		for(int b : omz) order.push_back(b);
		for(int b : osz) order.push_back(b);
		for(int b : mz) order.push_back(b);
		for(int b : sz) order.push_back(b);
	} else {
		for(int b : mz) order.push_back(b);
		for(int b : sz) order.push_back(b);
		for(int b : omz) order.push_back(b);
		for(int b : osz) order.push_back(b);
	}
	std::vector<int> avail;
	for(int b : order)
		if(!(flag & (1u << b)) && std::find(avail.begin(), avail.end(), b) == avail.end())
			avail.push_back(b);
	if(avail.empty())
		avail.push_back(0);
	std::vector<uint8_t> r;
	for(int i = 0; i < need; ++i) {
		int b = avail[(i + retry) % avail.size()];
		uint8_t p = (b < 16) ? (uint8_t)c.me : (uint8_t)c.op;
		int lb = b % 16;
		uint8_t loc = lb < 8 ? LOCATION_MZONE : LOCATION_SZONE;
		uint8_t seq = (uint8_t)(lb < 8 ? lb : lb - 8);
		r.push_back(p);
		r.push_back(loc);
		r.push_back(seq);
	}
	return r;
}

std::vector<uint8_t> DuelAI::SelectPosition(const Ctx& c, const uint8_t* msg, int retry) {
	uint32_t code = Read32(msg + 2);
	uint8_t positions = msg[6];
	std::vector<uint8_t> allowed;
	for(uint8_t p : { (uint8_t)POS_FACEUP_ATTACK, (uint8_t)POS_FACEDOWN_ATTACK, (uint8_t)POS_FACEUP_DEFENSE, (uint8_t)POS_FACEDOWN_DEFENSE })
		if(positions & p)
			allowed.push_back(p);
	if(allowed.empty())
		return Int(POS_FACEUP_ATTACK);
	if(retry > 0)
		return Int(allowed[retry % allowed.size()]);
	if(level == AI_LEVEL_EASY)
		return Int(allowed[Rand((int)allowed.size())]);
	card_data cd;
	read_card(code, &cd);
	int atk = cd.attack < 0 ? 0 : cd.attack, def = cd.defense < 0 ? 0 : cd.defense;
	bool attack = (cd.type & TYPE_LINK) || atk >= def;
	if(level == AI_LEVEL_HARD) // hard also looks at what the opponent has on the field
		attack = (cd.type & TYPE_LINK) || CountMonsters(c, c.op) == 0 || atk >= OppMaxAttack(c) || (atk >= def && def < OppMaxAttack(c));
	auto has = [&](uint8_t p) { return std::find(allowed.begin(), allowed.end(), p) != allowed.end(); };
	if(attack && has(POS_FACEUP_ATTACK))
		return Int(POS_FACEUP_ATTACK);
	if(has(POS_FACEUP_DEFENSE))
		return Int(POS_FACEUP_DEFENSE);
	if(has(POS_FACEDOWN_DEFENSE))
		return Int(POS_FACEDOWN_DEFENSE);
	return Int(allowed[0]);
}

std::vector<uint8_t> DuelAI::SelectCounter(const Ctx& c, const uint8_t* msg, int retry) {
	uint16_t countertype;
	std::memcpy(&countertype, msg + 2, 2);
	uint16_t count;
	std::memcpy(&count, msg + 4, 2);
	auto& sel = c.f->core.select_cards;
	int n = (int)sel.size();
	std::vector<int> idx(n);
	std::iota(idx.begin(), idx.end(), 0);
	// own cards first: removing counters is usually a cost
	std::stable_sort(idx.begin(), idx.end(), [&](int a, int b) {
		return (sel[a]->current.controler == c.me) > (sel[b]->current.controler == c.me);
	});
	if(retry > 0 && n > 0)
		std::rotate(idx.begin(), idx.begin() + (retry % n), idx.end());
	std::vector<uint16_t> take(n, 0);
	int left = count;
	for(int i : idx) {
		int have = sel[i]->get_counter(countertype);
		int t = std::min(have, left);
		take[i] = (uint16_t)t;
		left -= t;
	}
	std::vector<uint8_t> r(n * 2);
	std::memcpy(r.data(), take.data(), n * 2);
	return r;
}

std::vector<uint8_t> DuelAI::SelectSum(const Ctx& c, const uint8_t* msg, int retry) {
	bool exact = msg[1] == 0;
	int32_t acc = (int32_t)Read32(msg + 3);
	int smin = msg[7], smax = msg[8];
	auto& must = c.f->core.must_select_cards;
	auto& sel = c.f->core.select_cards;
	int mcount = (int)std::min<size_t>(must.size(), 255);
	int n = (int)sel.size();
	if(smax < smin)
		smax = smin;
	std::vector<uint32_t> params;
	for(int i = 0; i < mcount; ++i)
		params.push_back(must[i]->sum_param);
	std::vector<int> idx(n);
	std::iota(idx.begin(), idx.end(), 0);
	if(level == AI_LEVEL_EASY || retry > 0)
		std::shuffle(idx.begin(), idx.end(), rng);
	else {
		Intent intent = IntentOfHint(question_hint);
		if(intent == INTENT_UNKNOWN)
			intent = INTENT_COST; // sums are almost always materials or tributes
		std::stable_sort(idx.begin(), idx.end(), [&](int a, int b) { return SelectScore(c, sel[a], intent) > SelectScore(c, sel[b], intent); });
	}
	std::vector<int> chosen;
	long nodes = 0;
	std::function<bool(int)> dfs = [&](int start) -> bool {
		if(++nodes > 200000)
			return false;
		int k = (int)chosen.size();
		if(k >= smin && k <= smax && k + mcount > 0 && SumCheckExact(params, 0, acc, 0xffff))
			return true;
		if(k >= smax)
			return false;
		for(int j = start; j < n; ++j) {
			chosen.push_back(idx[j]);
			params.push_back(sel[idx[j]]->sum_param);
			if(dfs(j + 1))
				return true;
			chosen.pop_back();
			params.pop_back();
		}
		return false;
	};
	if(exact) {
		if(!dfs(0)) {
			chosen.clear();
			for(int j = 0; j < smin && j < n; ++j)
				chosen.push_back(idx[j]);
		}
	} else {
		// "At least this much" (Ferret Flames, Ritual Summons, ...): the engine sends no limit on the number of
		// cards (min and max are both 0), but refuses a card the total does not need. Take the first ones until
		// the total is reached, then put back what turned out not to be needed, the best card first.
		auto total = [&]() {
			int32_t sum = 0;
			for(auto p : params) {
				int32_t o1, o2;
				field::get_sum_params(p, o1, o2);
				sum += std::max(o1, o2);
			}
			return sum;
		};
		for(int j = 0; j < n && total() < acc; ++j) {
			chosen.push_back(idx[j]);
			params.push_back(sel[idx[j]]->sum_param);
		}
		for(int k = (int)chosen.size() - 1; k >= 0; --k) {
			uint32_t param = params[mcount + k];
			params.erase(params.begin() + mcount + k);
			if(total() >= acc)
				chosen.erase(chosen.begin() + k);
			else
				params.insert(params.begin() + mcount + k, param);
		}
	}
	std::vector<uint8_t> r{ (uint8_t)(mcount + chosen.size()) };
	for(int i = 0; i < mcount; ++i)
		r.push_back(0);
	for(int i : chosen)
		r.push_back((uint8_t)i);
	return r;
}

std::vector<uint8_t> DuelAI::AnnounceRace(const Ctx& c, const uint8_t* msg, bool attribute, int retry) {
	int count = msg[2];
	uint32_t available = Read32(msg + 3);
	std::vector<std::pair<int, uint32_t>> bits; // (-frequency, bit)
	for(int b = 0; b < 32; ++b) {
		uint32_t bit = 1u << b;
		if(!(available & bit))
			continue;
		int freq = 0;
		if(level != AI_LEVEL_EASY) {
			for(auto* pcard : c.pd->cards)
				if(pcard->owner == c.op && (pcard->data.type & TYPE_MONSTER) && ((attribute ? pcard->data.attribute : pcard->data.race) & bit))
					++freq;
		}
		bits.push_back({ -freq, bit });
	}
	if(level == AI_LEVEL_EASY)
		std::shuffle(bits.begin(), bits.end(), rng);
	else
		std::stable_sort(bits.begin(), bits.end());
	if(retry > 0 && !bits.empty())
		std::rotate(bits.begin(), bits.begin() + (retry % bits.size()), bits.end());
	uint32_t r = 0;
	for(int i = 0; i < count && i < (int)bits.size(); ++i)
		r |= bits[i].second;
	return Int((int32_t)r);
}

std::vector<uint8_t> DuelAI::AnnounceCard(const Ctx& c, const uint8_t* msg, int retry) {
	int count = msg[2];
	std::vector<uint32_t> ops;
	for(int i = 0; i < count; ++i)
		ops.push_back(Read32(msg + 3 + i * 4));
	// the opponent's cards first (most copies first), then our own
	std::map<uint32_t, int> freq;
	std::map<uint32_t, card_data> datas;
	for(auto* pcard : c.pd->cards) {
		if(!pcard->data.code || pcard->data.alias)
			continue;
		bool theirs = pcard->owner == c.op;
		freq[pcard->data.code] += theirs ? 100 : 1;
		datas[pcard->data.code] = pcard->data;
	}
	std::vector<std::pair<int, uint32_t>> cand;
	for(auto& it : freq)
		if(Declarable(datas[it.first], ops))
			cand.push_back({ -it.second, it.first });
	std::sort(cand.begin(), cand.end());
	if(cand.empty()) {
		// Nothing in this duel fits. The engine cannot list its cards, so try the names that the question itself
		// allows, then cards of every kind that scripts ask for.
		std::vector<uint32_t> codes;
		for(size_t i = 1; i < ops.size(); ++i)
			if(ops[i] == OPCODE_ISCODE)
				codes.push_back(ops[i - 1]);
		codes.insert(codes.end(), {
			89631139, 46986414, 70781052, // Blue-Eyes White Dragon, Dark Magician, Summoned Skull
			55144522, 83764718, 5318639, 12580477, 44095762, // Spells and a Trap: Pot of Greed, ..., Mirror Force
			41172955, 86445415, // Green and Red Gadget: "a Gadget monster with another name"
			16178681, 4836680, // Odd-Eyes Pendulum Dragon, Performapal Odd-Eyes Seer: the same for "Odd-Eyes"
		});
		for(uint32_t code : codes) {
			card_data cd;
			cd.clear();
			read_card(code, &cd);
			if(cd.code == code && Declarable(cd, ops))
				cand.push_back({ 0, code });
		}
		if(cand.empty())
			for(uint32_t code : codes)
				cand.push_back({ 0, code });
	}
	int pick = level == AI_LEVEL_EASY ? Rand(std::min<int>(3, (int)cand.size())) : 0;
	return Int((int32_t)cand[(pick + retry) % cand.size()].second);
}

std::vector<uint8_t> DuelAI::AnnounceNumber(const Ctx& c, const uint8_t* msg, int retry) {
	int count = msg[2];
	if(count <= 0)
		return Int(0);
	int pick = 0;
	if(level == AI_LEVEL_EASY)
		pick = Rand(count);
	else {
		// prefer the most common level among the opponent's monsters, if it is offered
		std::map<uint32_t, int> lv;
		for(auto* pcard : c.pd->cards)
			if(pcard->owner == c.op && (pcard->data.type & TYPE_MONSTER))
				++lv[pcard->data.level & 0xff];
		int best = -1;
		for(int i = 0; i < count; ++i) {
			uint32_t v = Read32(msg + 3 + i * 4);
			auto it = lv.find(v);
			int f = it == lv.end() ? 0 : it->second;
			if(f > best) {
				best = f;
				pick = i;
			}
		}
	}
	return Int((pick + retry) % count);
}

}
