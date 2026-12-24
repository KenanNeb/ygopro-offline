#ifndef DUEL_AI_H
#define DUEL_AI_H

// Built-in computer opponent.
// It answers the duel engine's questions (MSG_SELECT_*, MSG_ANNOUNCE_*, ...) for one player.
// It reads the duel state straight from ocgcore, so it works with any deck and needs no
// external program. Three levels play differently:
//   easy   - plays legal but mostly random moves, attacks without checking, often skips actions
//   medium - plays its cards greedily and attacks when it does not lose the battle
//   hard   - weighs tributes, keeps traps for the opponent's turn, answers the opponent's
//            effects, only attacks when it wins the battle and picks the best targets

#include <cstddef>
#include <cstdint>
#include <map>
#include <random>
#include <set>
#include <utility>
#include <vector>

class card;
class effect;
class field;
class duel;

namespace ygo {

enum AILevel : int {
	AI_LEVEL_EASY = 0,
	AI_LEVEL_MEDIUM = 1,
	AI_LEVEL_HARD = 2,
};

class DuelAI {
public:
	DuelAI(int level, uint32_t seed);

	int Level() const { return level; }
	// HINT_SELECTMSG that arrived before the next question
	void NoteHint(uint32_t hint) { last_hint = hint; }
	// True for the messages that wait for an answer
	static bool IsSelectMessage(uint8_t msg);
	// msg points at the message id. retry > 0 means the engine refused the previous answer
	// to the same question that many times. Returns the bytes of the answer (CTOS_RESPONSE data).
	std::vector<uint8_t> Respond(intptr_t pduel, const uint8_t* msg, size_t len, int retry);
	// Rock-paper-scissors before the duel: 1-3
	uint8_t HandChoice();
	// After winning rock-paper-scissors: go first?
	bool GoFirst();
	// The engine keeps refusing the answers: give up instead of locking the duel
	bool Stuck() const { return stuck; }

	// stats, for tests
	int idle_actions{ 0 };
	int attacks{ 0 };
	int chains{ 0 };

private:
	struct Ctx {
		duel* pd;
		field* f;
		int me;
		int op;
	};
	enum Intent { INTENT_UNKNOWN, INTENT_HARM, INTENT_COST, INTENT_GAIN };

	int level;
	std::mt19937 rng;
	uint32_t last_hint{ 0 };
	uint32_t question_hint{ 0 };
	uint8_t last_type{ 0 };
	int self{ 0 };
	bool stuck{ false };
	uint32_t turn_seen{ 0xffffffff };
	int idle_this_turn{ 0 };
	int chains_this_turn{ 0 };
	int battle_cmds_this_turn{ 0 };
	std::map<std::pair<int, const void*>, int> used_this_turn;
	std::set<const card*> declined_attackers;
	std::set<int> refused_idle; // idle answers refused by the engine for the current question
	int last_idle_answer{ -1 };
	bool forced_attack{ false };    // the last attack was the only way on: it may not be taken back
	int command_step{ 0 };          // buttons of Enemy Controller's command already entered
	bool command_tribute{ false };  // which of its two commands

	bool Chance(int percent);
	int Rand(int n);
	void NewTurnCheck(const Ctx& c);
	int Used(int kind, const void* key) const;
	void Use(int kind, const void* key);

	int Value(card* pcard) const;
	int AttackOf(card* pcard) const;
	int DefenseOf(card* pcard, bool for_attacker) const;
	int OppMaxAttack(const Ctx& c) const;
	int CountMonsters(const Ctx& c, int player) const;
	int CountOnField(const Ctx& c, int player) const;
	int BattleGain(card* attacker, card* target) const;
	int BestTargetGain(const Ctx& c, card* attacker, card** best) const;
	bool ShouldSet(const Ctx& c, card* pcard) const;
	int TributesNeeded(card* pcard) const;
	int CheapestTributeValue(const Ctx& c, int count) const;
	Intent IntentOfHint(uint32_t hint) const;
	int SelectScore(const Ctx& c, card* pcard, Intent intent) const;
	int OwnDeckLoss(const Ctx& c, card* handler, effect* peffect) const;
	bool ThrowsDeckAway(const Ctx& c, card* handler, effect* peffect) const;
	int EffectScoreIdle(const Ctx& c, card* handler, effect* peffect) const;
	int EffectScoreChain(const Ctx& c, card* handler, effect* peffect, uint32_t flag) const;

	std::vector<uint8_t> Int(int32_t v) const;
	std::vector<uint8_t> Idle(const Ctx& c, int retry);
	std::vector<uint8_t> Battle(const Ctx& c, int retry);
	std::vector<uint8_t> Chain(const Ctx& c, const uint8_t* msg, int retry);
	std::vector<uint8_t> YesNo(const Ctx& c, uint32_t desc, bool effect_yn, int retry);
	std::vector<uint8_t> Command(const uint8_t* msg, int retry);
	std::vector<uint8_t> Option(const uint8_t* msg, size_t len, int retry);
	std::vector<uint8_t> SelectCard(const Ctx& c, const uint8_t* msg, int retry);
	std::vector<uint8_t> SelectUnselect(const Ctx& c, const uint8_t* msg, int retry);
	std::vector<uint8_t> SelectTribute(const Ctx& c, const uint8_t* msg, int retry);
	std::vector<uint8_t> SelectPlace(const Ctx& c, const uint8_t* msg, bool disfield, int retry);
	std::vector<uint8_t> SelectPosition(const Ctx& c, const uint8_t* msg, int retry);
	std::vector<uint8_t> SelectCounter(const Ctx& c, const uint8_t* msg, int retry);
	std::vector<uint8_t> SelectSum(const Ctx& c, const uint8_t* msg, int retry);
	std::vector<uint8_t> AnnounceRace(const Ctx& c, const uint8_t* msg, bool attribute, int retry);
	std::vector<uint8_t> AnnounceCard(const Ctx& c, const uint8_t* msg, int retry);
	std::vector<uint8_t> AnnounceNumber(const Ctx& c, const uint8_t* msg, int retry);
};

}

#endif // DUEL_AI_H
