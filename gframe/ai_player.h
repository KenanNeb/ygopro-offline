#ifndef AI_PLAYER_H
#define AI_PLAYER_H

// The built-in computer opponent as a player of the room.
// It sits in the server like a connected player, but without a socket: the server hands it
// the packets it would send to a client (NetServer::Send* -> Receive), and a timer on the
// server's event loop sends its answers back through NetServer::HandleCTOSPacket.
// The decisions themselves are made by DuelAI (duel_ai.h).

#include <cstdint>
#include <vector>
#include "network.h"
#include "duel_ai.h"

struct event;
struct event_base;

namespace ygo {

class AIPlayer {
public:
	// deck: main and extra deck codes first (mainc of them), then the side deck
	AIPlayer(event_base* base, int level, const std::vector<uint32_t>& deck, uint32_t mainc, const wchar_t* name);
	~AIPlayer();
	AIPlayer(const AIPlayer&) = delete;
	AIPlayer& operator=(const AIPlayer&) = delete;

	// Takes a seat in the room, as a client does with CTOS_JOIN_GAME.
	void Join(const wchar_t* pass);
	// A packet the server sends to this player: proto and its data.
	void Receive(uint8_t proto, const uint8_t* data, size_t len);
	// The room dropped this player (kicked before the duel).
	void Detach();

	DuelPlayer dp;

private:
public:
	// called by the timer
	void Tick();

private:
	void Send(uint8_t proto, const void* data = nullptr, size_t len = 0);
	void SendDeck();

	DuelAI ai;
	event* timer{};
	std::vector<uint32_t> deck;
	uint32_t mainc{};
	bool deck_pending{ false };
	bool ready_pending{ false };
	bool hand_pending{ false };
	bool tp_pending{ false };
	bool side_pending{ false };
	bool question_pending{ false };
	std::vector<uint8_t> question;
	int retry{ 0 };
	bool detached{ false };
};

}

#endif // AI_PLAYER_H
