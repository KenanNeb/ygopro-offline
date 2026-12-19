#include "story_data.h"
#include <cstdlib>
#include <sstream>

namespace ygo {

static std::string Trim(const std::string& s) {
	size_t a = 0, b = s.size();
	while(a < b && (s[a] == ' ' || s[a] == '\t' || s[a] == '\r' || s[a] == '\n'))
		++a;
	while(b > a && (s[b - 1] == ' ' || s[b - 1] == '\t' || s[b - 1] == '\r' || s[b - 1] == '\n'))
		--b;
	return s.substr(a, b - a);
}

static bool ParseInt(const std::string& s, int* out) {
	if(s.empty() || s.size() > 4)
		return false;
	for(char c : s)
		if(c < '0' || c > '9')
			return false;
	*out = std::atoi(s.c_str());
	return true;
}

static bool SafeName(const std::string& s, bool allow_dot) {
	if(s.empty() || s.size() > 60 || s[0] == ' ' || s[0] == '.')
		return false;
	for(char c : s) {
		bool ok = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == ' ' || c == '-' || c == '_'
			|| (allow_dot && c == '.');
		if(!ok)
			return false;
	}
	return true;
}

static bool Fail(std::string* error, int line, const std::string& what) {
	if(error) {
		std::ostringstream os;
		os << "line " << line << ": " << what;
		*error = os.str();
	}
	return false;
}

bool ParseStoryBook(const std::string& text, StoryBook* out, std::string* error) {
	if(!out)
		return false;
	StoryBook book;
	std::istringstream in(text);
	std::string raw;
	int line = 0;
	StoryChapter* cur = nullptr;
	while(std::getline(in, raw)) {
		++line;
		std::string s = Trim(raw);
		if(s.empty() || s[0] == '#')
			continue;
		if(s[0] == '[') {
			int n = 0;
			if(s.back() != ']' || !ParseInt(s.substr(1, s.size() - 2), &n))
				return Fail(error, line, "bad chapter line");
			if(n != book.Count() + 1)
				return Fail(error, line, "chapters must be numbered 1, 2, 3 ... in order");
			if(book.Count() >= STORY_MAX_CHAPTERS)
				return Fail(error, line, "too many chapters");
			book.chapters.emplace_back();
			cur = &book.chapters.back();
			continue;
		}
		size_t eq = s.find('=');
		if(eq == std::string::npos)
			return Fail(error, line, "expected key = value");
		if(!cur)
			return Fail(error, line, "value before the first chapter");
		std::string key = Trim(s.substr(0, eq)), value = Trim(s.substr(eq + 1));
		int n = 0;
		if(key == "deck") {
			if(!SafeName(value, true))
				return Fail(error, line, "bad deck file name");
			cur->deck = value;
		} else if(key == "level") {
			if(!ParseInt(value, &n) || n > 2)
				return Fail(error, line, "level is 0, 1 or 2");
			cur->level = n;
		} else if(key == "reward_deck") {
			if(!SafeName(value, false))
				return Fail(error, line, "reward deck: letters, digits, space, - and _ only");
			cur->reward_deck = value;
		} else if(key == "stand") {
			if(!ParseInt(value, &n) || n > 15)
				return Fail(error, line, "bad stand");
			cur->stand = n;
		} else if(key == "disk") {
			if(!ParseInt(value, &n) || n > 15)
				return Fail(error, line, "bad disk");
			cur->disk = n;
		} else {
			return Fail(error, line, "unknown key " + key);
		}
	}
	if(book.chapters.empty())
		return Fail(error, line, "no chapters");
	for(int i = 0; i < book.Count(); ++i)
		if(book.chapters[i].deck.empty())
			return Fail(error, line, "chapter " + std::to_string(i + 1) + " has no deck");
	*out = book;
	return true;
}

void ParseStoryTexts(const std::string& text, StoryTexts* out) {
	if(!out)
		return;
	std::istringstream in(text);
	std::string raw;
	bool first = true;
	while(std::getline(in, raw)) {
		if(first) {
			first = false;
			if(raw.size() >= 3 && (unsigned char)raw[0] == 0xEF && (unsigned char)raw[1] == 0xBB && (unsigned char)raw[2] == 0xBF)
				raw = raw.substr(3);  // UTF-8 mark
		}
		std::string s = Trim(raw);
		if(s.empty() || s[0] == '#')
			continue;
		size_t eq = s.find('=');
		if(eq == std::string::npos)
			continue;
		std::string key = Trim(s.substr(0, eq)), value = Trim(s.substr(eq + 1));
		if(key.empty())
			continue;
		std::string text_value;
		for(size_t i = 0; i < value.size(); ++i) {
			if(value[i] == '\\' && i + 1 < value.size() && value[i + 1] == 'n') {
				text_value += '\n';
				++i;
			} else {
				text_value += value[i];
			}
		}
		(*out)[key] = text_value;
	}
}

std::string StoryText(const StoryTexts& chosen, const StoryTexts& english, const std::string& key) {
	auto it = chosen.find(key);
	if(it != chosen.end() && !it->second.empty())
		return it->second;
	it = english.find(key);
	if(it != english.end() && !it->second.empty())
		return it->second;
	return key;
}

std::vector<std::string> StoryTextKeys(const StoryBook& book) {
	std::vector<std::string> keys = { "title", "prologue", "complete" };
	for(int i = 1; i <= book.Count(); ++i)
		for(const char* part : { "name", "title", "place", "intro", "win", "lose" })
			keys.push_back(std::to_string(i) + "." + part);
	return keys;
}

int ClampStoryProgress(int progress, const StoryBook& book) {
	if(progress < 0)
		return 0;
	if(progress > book.Count())
		return book.Count();
	return progress;
}

bool StoryChapterOpen(int chapter, int progress) {
	return chapter >= 0 && chapter <= progress;
}

bool StoryChapterWon(int chapter, int progress) {
	return chapter >= 0 && chapter < progress;
}

int StoryProgressAfterWin(int chapter, int progress) {
	if(!StoryChapterOpen(chapter, progress))
		return progress;
	return chapter + 1 > progress ? chapter + 1 : progress;
}

bool StoryFirstWin(int chapter, int progress) {
	return chapter == progress;
}

int StoryLockingChapter(const StoryBook& book, StoryRewardKind kind, int option) {
	for(int i = 0; i < book.Count(); ++i) {
		const StoryChapter& c = book.chapters[i];
		if((kind == STORY_REWARD_STAND && c.stand == option) || (kind == STORY_REWARD_DISK && c.disk == option))
			return i + 1;
	}
	return 0;
}

bool StoryRewardUnlocked(const StoryBook& book, StoryRewardKind kind, int option, int progress) {
	int chapter = StoryLockingChapter(book, kind, option);
	return chapter == 0 || progress >= chapter;
}

}
