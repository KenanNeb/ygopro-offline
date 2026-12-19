#include "ai_player.h"
#include "netserver.h"
#include "../ocgcore/common.h"
#include <cstring>
#include <random>
#include <event2/event.h>

namespace ygo {

namespace {

// time between two answers, so the human can follow what the computer does
constexpr long AI_STEP_USEC = 250000;

void AITimer(EventSocket, short, void* arg) {
	static_cast<AIPlayer*>(arg)->Tick();
}

uint32_t NewSeed() {
	std::random_device rd;
	return rd();
}

}

AIPlayer::AIPlayer(event_base* base, int level, const std::vector<uint32_t>& deck_codes, uint32_t main_count, const wchar_t* name)
	: ai(level, NewSeed()), deck(deck_codes), mainc(main_count) {
	if(mainc > deck.size())
		mainc = (uint32_t)deck.size();
	BufferIO::CopyCharArray(name, dp.name);
	dp.type = 0xff;
	dp.ai = this;
	timer = event_new(base, -1, EV_PERSIST, AITimer, this);
	timeval step = { 0, AI_STEP_USEC };
	event_add(timer, &step);
}
AIPlayer::~AIPlayer() {
	if(timer) {
		event_del(timer);
		event_free(timer);
	}
}
void AIPlayer::Send(uint8_t proto, const void* data, size_t len) {
	unsigned char buf[1 + 1024];
	if(len > sizeof buf - 1)
		len = sizeof buf - 1;
	buf[0] = proto;
	if(len)
		std::memcpy(buf + 1, data, len);
	NetServer::HandleCTOSPacket(&dp, buf, len + 1);
}
void AIPlayer::SendDeck() {
	std::vector<uint32_t> buf;
	buf.push_back(mainc);
	buf.push_back((uint32_t)deck.size() - mainc);
	buf.insert(buf.end(), deck.begin(), deck.end());
	Send(CTOS_UPDATE_DECK, buf.data(), buf.size() * sizeof(uint32_t));
}
void AIPlayer::Join(const wchar_t* pass) {
	CTOS_JoinGame pkt;
	pkt.version = PRO_VERSION;
	BufferIO::CopyCharArray(pass, pkt.pass);
	Send(CTOS_JOIN_GAME, &pkt, sizeof pkt);
	if(dp.game && dp.type <= 1) {
		deck_pending = true;
		ready_pending = true;
	}
}
void AIPlayer::Detach() {
	detached = true;
	dp.game = nullptr;
	if(timer)
		event_del(timer);
}
void AIPlayer::Receive(uint8_t proto, const uint8_t* data, size_t len) {
	switch(proto) {
	case STOC_GAME_MSG: {
		if(len < 1)
			return;
		uint8_t msg = data[0];
		if(msg == MSG_HINT) {
			if(len >= 7 && data[1] == HINT_SELECTMSG) {
				uint32_t hint;
				std::memcpy(&hint, data + 3, sizeof hint);
				ai.NoteHint(hint);
			}
		} else if(msg == MSG_RETRY) {
			if(!question.empty()) {
				++retry;
				question_pending = true;
			}
		} else if(DuelAI::IsSelectMessage(msg)) {
			question.assign(data, data + len);
			retry = 0;
			question_pending = true;
		} else if(msg == MSG_WIN || msg == MSG_START) {
			question.clear();
			question_pending = false;
		}
		break;
	}
	case STOC_SELECT_HAND:
		hand_pending = true;
		break;
	case STOC_SELECT_TP:
		tp_pending = true;
		break;
	case STOC_CHANGE_SIDE:
		// match: keep the same deck for the next duel
		side_pending = true;
		break;
	case STOC_DUEL_END:
		question.clear();
		question_pending = false;
		break;
	default:
		break;
	}
}
void AIPlayer::Tick() {
	if(detached || !dp.game)
		return;
	DuelMode* game = dp.game;
	if(deck_pending) {
		deck_pending = false;
		SendDeck();
		return;
	}
	if(ready_pending) {
		ready_pending = false;
		Send(CTOS_HS_READY);
		return;
	}
	if(hand_pending && dp.state == CTOS_HAND_RESULT) {
		hand_pending = false;
		CTOS_HandResult res;
		res.res = ai.HandChoice();
		Send(CTOS_HAND_RESULT, &res, sizeof res);
		return;
	}
	if(tp_pending && dp.state == CTOS_TP_RESULT) {
		tp_pending = false;
		CTOS_TPResult res;
		res.res = ai.GoFirst() ? 1 : 0;
		Send(CTOS_TP_RESULT, &res, sizeof res);
		return;
	}
	if(side_pending && dp.state == CTOS_UPDATE_DECK) {
		side_pending = false;
		SendDeck();
		return;
	}
	if(!question_pending || !game->pduel)
		return;
	if(dp.state == CTOS_TIME_CONFIRM) {
		Send(CTOS_TIME_CONFIRM);
		return;
	}
	if(dp.state != CTOS_RESPONSE)
		return;
	question_pending = false;
	auto answer = ai.Respond(game->pduel, question.data(), question.size(), retry);
	if(ai.Stuck()) {
		// the engine refuses every answer: give the duel up rather than freeze it
		question.clear();
		Send(CTOS_SURRENDER);
		return;
	}
	if(answer.empty())
		answer.push_back(0);
	if(answer.size() > SIZE_RETURN_VALUE)
		answer.resize(SIZE_RETURN_VALUE);
	Send(CTOS_RESPONSE, answer.data(), answer.size());
}

}
