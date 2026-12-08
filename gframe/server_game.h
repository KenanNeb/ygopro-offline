#ifndef YGOPRO_SERVER_GAME_H
#define YGOPRO_SERVER_GAME_H

// Stand-in for game.h in the headless server build (YGOPRO_SERVER_MODE).
// The duel and data code only needs a few settings and a debug log from Game,
// so the server provides those without Irrlicht, a window or a GUI.

#include <ctime>
#include "config.h"

// Same values as in game.h
#define SIZE_QUERY_BUFFER	0x4000
#define AVAIL_OCG					0x1
#define AVAIL_TCG					0x2
#define AVAIL_CUSTOM				0x4
#define AVAIL_SC					0x8
#define AVAIL_OCGTCG				(AVAIL_OCG|AVAIL_TCG)
#define AVAIL_RUSH					0x200

namespace ygo {

struct ServerConfig {
	int prefer_expansion_script{ 0 };
	wchar_t bot_deck_path[256]{ L"./botdeck" };
};

struct ServerDeckBuilder {
	void RefreshPackListScroll() {}
};

class Game {
public:
	ServerConfig gameConf;
	bool is_building{ false };
	ServerDeckBuilder deckBuilder;
	void AddDebugMsg(const char* msgbuf) {
		std::fprintf(stderr, "[script] %s\n", msgbuf);
	}
};

extern Game* mainGame;

}

#endif // YGOPRO_SERVER_GAME_H
