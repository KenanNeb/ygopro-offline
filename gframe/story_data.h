#ifndef STORY_DATA_H
#define STORY_DATA_H

#include <map>
#include <string>
#include <vector>

namespace ygo {

// Story mode (main menu > Story): a short campaign of our own, one duel against the built-in computer
// opponent per chapter. Chapters open one after another; each first win gives a reward.
// This file holds the parts that need no graphics, so tests can check them (tools/tests/story_test.cpp).
//
// story/story.conf lists the chapters:
//   [1]                     chapter number, from 1, in order
//   deck = 01_tural.ydk     the opponent's deck, in story/decks/
//   level = 0               the opponent's level: 0 easy, 1 medium, 2 hard
//   reward_deck = 1 Tural   on the first win this deck is copied to deck/Story/<name>.ydk (letters, digits, space, - _)
//   stand = 3               optional: companion stand unlocked by the first win (see companion_data.h)
//   disk = 6                optional: character editor duel disk unlocked by the first win (see avatar.h)
// story/text/<language>.conf holds the texts, "key = text" lines with \n for a new line:
//   title, prologue, complete, and for each chapter n: n.name, n.title, n.place, n.intro, n.win, n.lose.
// The player's progress is one number in system.conf: how many chapters are won (story_progress).

constexpr int STORY_MAX_CHAPTERS = 20;
constexpr int STORY_STRING_MENU = 1630;      // strings.conf: main menu button, then the window's texts
constexpr int STORY_STRING_START = 1631;
constexpr int STORY_STRING_BACK = 1632;
constexpr int STORY_STRING_SEALS = 1633;     // "Seals: %d / %d"
constexpr int STORY_STRING_LOCKED = 1634;    // name of a chapter not open yet
constexpr int STORY_STRING_LOCKED_HINT = 1635;
constexpr int STORY_STRING_REWARD = 1636;    // "Reward:"
constexpr int STORY_STRING_REWARD_DECK = 1637;   // "%ls's deck (deck list: Story)"
constexpr int STORY_STRING_REWARD_STAND = 1638;  // "Companion stand: %ls"
constexpr int STORY_STRING_REWARD_DISK = 1639;   // "A new duel disk for your character"
constexpr int STORY_STRING_WON = 1640;       // the result window's title after a win
constexpr int STORY_STRING_LOST = 1641;
constexpr int STORY_STRING_UNLOCK_HINT = 1642;   // "Won in story mode, chapter %d"
constexpr int STORY_STRING_MISSING = 1643;
constexpr int STORY_STRING_DONE = 1644;      // mark of a won chapter in the list
constexpr int STORY_STRING_GOT = 1645;       // "You got:"
constexpr int STORY_STRING_REPLAY_NOTE = 1646;   // the reward was given already
constexpr const char* STORY_DECK_FOLDER = "Story";   // deck/Story/: the decks won in story mode

enum StoryRewardKind {
	STORY_REWARD_STAND = 0,
	STORY_REWARD_DISK,
};

struct StoryChapter {
	std::string deck;          // file name in story/decks/
	int level{ 0 };            // 0 easy, 1 medium, 2 hard
	std::string reward_deck;   // deck/Story/<reward_deck>.ydk, empty for none
	int stand{ -1 };           // companion stand unlocked, -1 none
	int disk{ -1 };            // character duel disk unlocked, -1 none
};

struct StoryBook {
	std::vector<StoryChapter> chapters;
	int Count() const { return (int)chapters.size(); }
};

// story/story.conf. False (with a reason in `error` when given) for a broken file: chapters missing or
// out of order, a missing deck, a level out of range, a reward deck name with other characters.
bool ParseStoryBook(const std::string& text, StoryBook* out, std::string* error = nullptr);

// story/text/<language>.conf: "key = text" lines; '#' lines are comments; "\n" in a text is a new line.
typedef std::map<std::string, std::string> StoryTexts;
void ParseStoryTexts(const std::string& text, StoryTexts* out);
// Text of `key` in the chosen language, else in English, else the key itself.
std::string StoryText(const StoryTexts& chosen, const StoryTexts& english, const std::string& key);
// The text keys a language file needs for this book.
std::vector<std::string> StoryTextKeys(const StoryBook& book);

// Progress: how many chapters are won (0 .. book.Count()). Chapters are numbered from 0 here.
int ClampStoryProgress(int progress, const StoryBook& book);
bool StoryChapterOpen(int chapter, int progress);      // can be played
bool StoryChapterWon(int chapter, int progress);
// Progress after winning `chapter`; replaying an old chapter changes nothing.
int StoryProgressAfterWin(int chapter, int progress);
// True when this win is the first win of the chapter (its rewards are given now).
bool StoryFirstWin(int chapter, int progress);

// Rewards that are locked until a chapter is won. LockingChapter: 1-based number of the chapter that unlocks
// the stand or disk option, 0 when no chapter does (it is always free).
int StoryLockingChapter(const StoryBook& book, StoryRewardKind kind, int option);
bool StoryRewardUnlocked(const StoryBook& book, StoryRewardKind kind, int option, int progress);

}

#endif
