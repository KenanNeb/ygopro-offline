#include "measure_harness.h"
int main(int argc, char** argv) {
	std::setvbuf(stdout, nullptr, _IOLBF, 0);
	std::string mode = argv[1];
	int rounds = std::atoi(argv[2]);
	init_engine();
	if(mode == "kaiba") {
		const char* kaiba[] = {
			"deck/Anime - Duel Monsters/Seto Kaiba - Battle City - Deck.ydk",
			"deck/Anime - Duel Monsters/[Manga] Seto Kaiba - Battle City - Deck.ydk",
			"deck/Anime - Duel Monsters/[Movie] Seto Kaiba - Pyramid of Light - Deck.ydk" };
		Deck joey; load_ydk("deck/Anime - Duel Monsters/Joey Wheeler - Battle City - Deck.ydk", joey);
		for(int level = 0; level < 3; ++level)
			for(auto* p : kaiba) {
				Deck d; load_ydk(p, d);
				int n = 0, frozen = 0, done = 0, longest = 0, wins = 0;
				for(int r = 0; r < rounds; ++r) {
					auto a = play(d, joey, level, 1, 200000 + r);
					++n; frozen += a.locked; done += a.winner >= 0; wins += a.winner == 0; longest = std::max(longest, a.repeats);
				}
				std::printf("KAIBA level %d %s: duels %d frozen %d finished %d kaiba wins %d longest %d\n", level, d.name.c_str(), n, frozen, done, wins, longest);
			}
		return 0;
	}
	// every deck, mirrored: argv[3] list file, argv[4] shard, argv[5] shards
	std::ifstream in(argv[3]);
	int shard = std::atoi(argv[4]), shards = std::atoi(argv[5]), i = 0, n = 0, locked = 0, done = 0;
	std::string line;
	while(std::getline(in, line)) {
		if(i++ % shards != shard) continue;
		Deck d;
		if(!load_ydk(line, d)) continue;
		for(int level = 1; level < 3; ++level)
			for(int r = 0; r < rounds; ++r) {
				auto a = play(d, d, level, level, 300000 + i * 10 + r);
				++n; locked += a.locked; done += a.winner >= 0;
				if(a.winner < 0 && !a.locked) std::printf("NOEND %s level %d seed %d turns %d\n", line.c_str(), level, 300000 + i * 10 + r, a.turns);
				if(a.locked) std::printf("LOCKED %s level %d seed %d repeats %d retries %d\n", line.c_str(), level, 300000 + i * 10 + r, a.repeats, a.retries);
			}
	}
	std::printf("ALL shard %d: duels %d locked %d finished %d\n", shard, n, locked, done);
}
