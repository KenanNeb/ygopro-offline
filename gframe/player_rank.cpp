#include "player_rank.h"
#include "file_system.h"
#include <cstdio>
#include <cstring>
#include <cstdlib>

namespace ygo {

// wins needed for rank 1..21
static const int rank_wins[RANK_COUNT] = {
	0, 2, 4, 7, 10, 14, 18, 23, 28, 34, 40,
	50, 60, 75, 90, 110, 130, 160, 200, 250, 300,
};

int RankFromWins(int wins) {
	int rank = 1;
	for(int i = 1; i < RANK_COUNT; ++i)
		if(wins >= rank_wins[i])
			rank = i + 1;
	return rank;
}
int WinsForNextRank(int wins) {
	int rank = RankFromWins(wins);
	return rank >= RANK_COUNT ? -1 : rank_wins[rank];
}
void RankTextureFile(int rank, char* buf, int size) {
	if(rank < 1)
		rank = 1;
	if(rank > RANK_COUNT)
		rank = RANK_COUNT;
	static const char* const steps[3] = { "", "s", "ss" };
	std::snprintf(buf, size, "textures/ranks/%d%s.png", (rank - 1) / 3 + 1, steps[(rank - 1) % 3]);
}

PlayerStats LoadPlayerStats(const char* file) {
	PlayerStats stats;
	FILE* fp = myfopen(file, "r");
	if(!fp)
		return stats;
	char line[256], key[64];
	int value;
	while(std::fgets(line, sizeof line, fp)) {
		if(line[0] == '#')
			continue;
		if(std::sscanf(line, "%63s = %d", key, &value) != 2 || value < 0)
			continue;
		if(!std::strcmp(key, "wins"))
			stats.wins = value;
		else if(!std::strcmp(key, "losses"))
			stats.losses = value;
		else if(!std::strcmp(key, "draws"))
			stats.draws = value;
	}
	std::fclose(fp);
	return stats;
}
void SavePlayerStats(const PlayerStats& stats, const char* file) {
	FILE* fp = myfopen(file, "w");
	if(!fp)
		return;
	std::fprintf(fp, "#duel results counted on this computer, they set the rank badge\n");
	std::fprintf(fp, "wins = %d\n", stats.wins);
	std::fprintf(fp, "losses = %d\n", stats.losses);
	std::fprintf(fp, "draws = %d\n", stats.draws);
	std::fclose(fp);
}

}
