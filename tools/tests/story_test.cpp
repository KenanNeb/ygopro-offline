// Tests for story mode's data (gframe/story_data.cpp) and the shipped story/ files.
// Build and run from the repository root:
//   g++ -std=c++14 -Wall -I gframe -o tools/tests/story_test tools/tests/story_test.cpp gframe/story_data.cpp gframe/companion_data.cpp gframe/avatar.cpp
//   tools/tests/story_test
#include <algorithm>
#include <cstdio>
#include <fstream>
#include <set>
#include <sstream>
#include <string>
#include "story_data.h"
#include "companion_data.h"
#include "avatar.h"

using namespace ygo;

static int failures = 0;
#define CHECK(cond) do { if(!(cond)) { std::printf("FAIL line %d: %s\n", __LINE__, #cond); ++failures; } } while(0)

static std::string ReadFile(const std::string& path) {
	std::ifstream in(path, std::ios::binary);
	if(!in)
		return std::string();
	std::ostringstream os;
	os << in.rdbuf();
	return os.str();
}

// main deck size of a .ydk (lines of digits before "#extra")
static int MainCount(const std::string& text) {
	std::istringstream in(text);
	std::string line;
	int n = 0;
	bool main = true;
	while(std::getline(in, line)) {
		if(!line.empty() && line.back() == '\r')
			line.pop_back();
		if(line.compare(0, 6, "#extra") == 0 || line.compare(0, 1, "!") == 0)
			main = false;
		else if(main && !line.empty() && line[0] >= '0' && line[0] <= '9')
			++n;
	}
	return n;
}

static bool ValidUtf8(const std::string& s) {
	size_t i = 0;
	while(i < s.size()) {
		unsigned char c = (unsigned char)s[i];
		int len = c < 0x80 ? 1 : (c >> 5) == 6 ? 2 : (c >> 4) == 14 ? 3 : (c >> 3) == 30 ? 4 : 0;
		if(!len || i + len > s.size())
			return false;
		for(int k = 1; k < len; ++k)
			if(((unsigned char)s[i + k] >> 6) != 2)
				return false;
		i += len;
	}
	return true;
}

int main() {
	// parsing
	StoryBook book;
	std::string err;
	CHECK(ParseStoryBook("[1]\ndeck = a.ydk\nlevel = 2\nreward_deck = 1 A\nstand = 3\n[2]\ndeck = b.ydk\ndisk = 6\n", &book, &err));
	CHECK(book.Count() == 2);
	CHECK(book.chapters[0].deck == "a.ydk" && book.chapters[0].level == 2 && book.chapters[0].reward_deck == "1 A");
	CHECK(book.chapters[0].stand == 3 && book.chapters[0].disk == -1);
	CHECK(book.chapters[1].level == 0 && book.chapters[1].reward_deck.empty() && book.chapters[1].disk == 6);
	StoryBook bad;
	CHECK(!ParseStoryBook("", &bad));
	CHECK(!ParseStoryBook("[2]\ndeck = a.ydk\n", &bad));                       // must start at 1
	CHECK(!ParseStoryBook("[1]\ndeck = a.ydk\n[3]\ndeck = b.ydk\n", &bad));    // gap
	CHECK(!ParseStoryBook("[1]\nlevel = 1\n", &bad));                          // no deck
	CHECK(!ParseStoryBook("[1]\ndeck = a.ydk\nlevel = 3\n", &bad));
	CHECK(!ParseStoryBook("[1]\ndeck = ../a.ydk\n", &bad));                    // no paths
	CHECK(!ParseStoryBook("[1]\ndeck = a.ydk\nreward_deck = ../x\n", &bad));
	CHECK(!ParseStoryBook("[1]\ndeck = a.ydk\nreward_deck = N\xc9\x99rgiz\n", &bad));  // ASCII names only
	CHECK(!ParseStoryBook("[1]\ndeck = a.ydk\ncolour = red\n", &bad));
	CHECK(!ParseStoryBook("deck = a.ydk\n[1]\n", &bad));
	CHECK(!ParseStoryBook("[1]\ndeck = a.ydk\n", nullptr));

	// texts
	StoryTexts az, en;
	ParseStoryTexts("# comment\ntitle = Yol\n1.intro = bir\\niki\nbroken line\n", &az);
	ParseStoryTexts("\xef\xbb\xbftitle = Road\nprologue = Long ago\n", &en);
	CHECK(StoryText(az, en, "title") == "Yol");
	CHECK(StoryText(az, en, "1.intro") == "bir\niki");
	CHECK(StoryText(az, en, "prologue") == "Long ago");   // falls back to English
	CHECK(StoryText(az, en, "nothing") == "nothing");
	CHECK(az.count("broken line") == 0);

	// progress
	CHECK(ClampStoryProgress(-1, book) == 0 && ClampStoryProgress(9, book) == 2 && ClampStoryProgress(1, book) == 1);
	CHECK(StoryChapterOpen(0, 0) && !StoryChapterOpen(1, 0) && StoryChapterOpen(1, 1));
	CHECK(!StoryChapterWon(0, 0) && StoryChapterWon(0, 1));
	CHECK(StoryProgressAfterWin(0, 0) == 1);
	CHECK(StoryProgressAfterWin(0, 2) == 2);   // replaying an old chapter
	CHECK(StoryProgressAfterWin(1, 0) == 0);   // not open yet: nothing changes
	CHECK(StoryFirstWin(1, 1) && !StoryFirstWin(0, 1));

	// locked rewards
	CHECK(StoryLockingChapter(book, STORY_REWARD_STAND, 3) == 1);
	CHECK(StoryLockingChapter(book, STORY_REWARD_STAND, 0) == 0);
	CHECK(StoryLockingChapter(book, STORY_REWARD_DISK, 6) == 2);
	CHECK(StoryRewardUnlocked(book, STORY_REWARD_STAND, 1, 0));
	CHECK(!StoryRewardUnlocked(book, STORY_REWARD_STAND, 3, 0) && StoryRewardUnlocked(book, STORY_REWARD_STAND, 3, 1));
	CHECK(!StoryRewardUnlocked(book, STORY_REWARD_DISK, 6, 1) && StoryRewardUnlocked(book, STORY_REWARD_DISK, 6, 2));

	// the shipped story
	StoryBook story;
	std::string conf = ReadFile("story/story.conf");
	CHECK(!conf.empty());
	CHECK(ParseStoryBook(conf, &story, &err));
	if(!err.empty())
		std::printf("story/story.conf: %s\n", err.c_str());
	CHECK(story.Count() >= 3);
	AvatarCounts counts;
	std::string parts = ReadFile("textures/avatar/parts.conf");
	CHECK(ParseAvatarParts(parts.c_str(), &counts));
	std::set<std::string> reward_names;
	int last_level = 0;
	for(int i = 0; i < story.Count(); ++i) {
		const StoryChapter& c = story.chapters[i];
		std::string deck = ReadFile("story/decks/" + c.deck);
		CHECK(!deck.empty());
		CHECK(MainCount(deck) >= 40 && MainCount(deck) <= 60);
		CHECK(c.level >= last_level);   // the opponents never get weaker
		last_level = c.level;
		CHECK(!c.reward_deck.empty() && reward_names.insert(c.reward_deck).second);
		if(c.stand >= 0)
			CHECK(c.stand >= 3 && c.stand < COMPANION_STYLE_COUNT);   // the first three stands are always free
		if(c.disk >= 0)
			CHECK(c.disk >= 1 && c.disk < counts.count[AVATAR_DISK]);
	}
	CHECK(story.chapters.back().level == 2);
	// every reward stand above the first three is won somewhere, so none is locked for ever
	for(int s = 3; s < COMPANION_STYLE_COUNT; ++s)
		CHECK(StoryLockingChapter(story, STORY_REWARD_STAND, s) > 0);

	// every language has every text
	std::vector<std::string> keys = StoryTextKeys(story);
	for(const char* lang : { "en", "az", "ru", "tr" }) {
		std::string path = std::string("story/text/") + lang + ".conf";
		std::string text = ReadFile(path);
		CHECK(!text.empty());
		CHECK(ValidUtf8(text));
		StoryTexts t;
		ParseStoryTexts(text, &t);
		for(const auto& k : keys)
			if(!t.count(k) || t[k].empty()) {
				std::printf("FAIL %s: no text for %s\n", path.c_str(), k.c_str());
				++failures;
			}
		for(const auto& kv : t)
			if(std::find(keys.begin(), keys.end(), kv.first) == keys.end()) {
				std::printf("FAIL %s: unknown key %s\n", path.c_str(), kv.first.c_str());
				++failures;
			}
		for(int i = 1; i <= story.Count(); ++i) {
			// the name is shown as the opponent's player name, which holds 20 characters
			std::string name = t[std::to_string(i) + ".name"];
			size_t chars = 0;
			for(unsigned char c : name)
				if((c >> 6) != 2)
					++chars;
			CHECK(chars > 0 && chars < 20);
		}
	}

	if(failures) {
		std::printf("story_test: %d failure(s)\n", failures);
		return 1;
	}
	std::printf("story_test: all passed (%d chapters)\n", story.Count());
	return 0;
}
