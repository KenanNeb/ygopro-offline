#ifndef PLAYER_RANK_H
#define PLAYER_RANK_H

// Local duel rank: this copy of the game counts its own duel results in player_stats.conf
// (there is no online ladder) and turns the number of wins into one of 21 badges,
// textures/ranks/<tier><step>.png: tier 1..7, step "", "s", "ss" (lowest to highest).

namespace ygo {

struct PlayerStats {
	int wins{ 0 };
	int losses{ 0 };
	int draws{ 0 };
};

constexpr int RANK_COUNT = 21;

// rank 1..RANK_COUNT for a number of wins (everyone starts at rank 1)
int RankFromWins(int wins);
// wins needed for the next rank, or -1 at the top rank
int WinsForNextRank(int wins);
// "textures/ranks/<tier><step>.png" for rank 1..RANK_COUNT
void RankTextureFile(int rank, char* buf, int size);

PlayerStats LoadPlayerStats(const char* file = "player_stats.conf");
void SavePlayerStats(const PlayerStats& stats, const char* file = "player_stats.conf");

}

#endif
