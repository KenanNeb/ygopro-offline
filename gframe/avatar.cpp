#include "avatar.h"
#include <cstdlib>
#include <cstring>
#include <map>
#include <sstream>

namespace ygo {

static const char* const kFolders[AVATAR_CATEGORY_COUNT] = {
	"outfit", "head", "face", "eyes", "glasses", "extras", "disk", "skin",
};

const AvatarLayer kAvatarLayers[AVATAR_LAYER_COUNT] = {
	{ AVATAR_EXTRAS, true },   // cape
	{ AVATAR_HEAD, true },     // long hair behind the body
	{ AVATAR_SKIN, false },
	{ AVATAR_OUTFIT, false },
	{ AVATAR_FACE, false },
	{ AVATAR_EYES, false },
	{ AVATAR_HEAD, false },
	{ AVATAR_GLASSES, false },
	{ AVATAR_EXTRAS, false },
	{ AVATAR_DISK, false },
};

const char* AvatarCategoryFolder(int category) {
	if(category < 0 || category >= AVATAR_CATEGORY_COUNT)
		return nullptr;
	return kFolders[category];
}

bool AvatarHasNone(int category) {
	return category == AVATAR_GLASSES || category == AVATAR_EXTRAS || category == AVATAR_DISK;
}

bool AvatarCloseUp(int category) {
	return category == AVATAR_HEAD || category == AVATAR_FACE || category == AVATAR_EYES || category == AVATAR_GLASSES;
}

static std::string Trim(std::string s) {
	const char* ws = " \t\r\n";
	s.erase(0, s.find_first_not_of(ws));
	s.erase(s.find_last_not_of(ws) + 1);
	return s;
}

static bool ToInt(const std::string& s, int lo, int hi, int* out) {
	if(s.empty())
		return false;
	char* end = nullptr;
	long n = std::strtol(s.c_str(), &end, 10);
	if(end == s.c_str() || *end || n < lo || n > hi)
		return false;
	*out = (int)n;
	return true;
}

bool ParseAvatarParts(const char* text, AvatarCounts* out) {
	if(!text || !out)
		return false;
	std::map<std::string, std::string> kv;
	std::istringstream in(text);
	std::string line;
	while(std::getline(in, line)) {
		if(line.empty() || line[0] == '#')
			continue;
		auto eq = line.find('=');
		if(eq == std::string::npos)
			continue;
		kv[Trim(line.substr(0, eq))] = Trim(line.substr(eq + 1));
	}
	AvatarCounts counts;
	for(int c = 0; c < AVATAR_CATEGORY_COUNT; ++c) {
		auto it = kv.find(kFolders[c]);
		if(it == kv.end() || !ToInt(it->second, 1, AVATAR_MAX_OPTIONS, &counts.count[c]))
			return false;
	}
	auto canvas = kv.find("canvas");
	if(canvas == kv.end())
		return false;
	std::istringstream cs(canvas->second);
	std::string w, h, extra;
	if(!(cs >> w >> h) || (cs >> extra) || !ToInt(w, 1, 4096, &counts.canvas_w) || !ToInt(h, 1, 4096, &counts.canvas_h))
		return false;
	*out = counts;
	return true;
}

bool AvatarParts::operator==(const AvatarParts& o) const {
	return std::memcmp(part, o.part, sizeof part) == 0;
}

uint32_t PackAvatar(const AvatarParts& parts) {
	uint32_t code = 0;
	for(int c = 0; c < AVATAR_CATEGORY_COUNT; ++c) {
		uint32_t v = parts.part[c] < AVATAR_MAX_OPTIONS ? parts.part[c] : 0;
		code |= v << (4 * c);
	}
	return code;  // every nibble is at most 14, so never AVATAR_NONE
}

void ClampAvatar(AvatarParts* parts, const AvatarCounts& counts) {
	for(int c = 0; c < AVATAR_CATEGORY_COUNT; ++c)
		if(parts->part[c] >= counts.count[c])
			parts->part[c] = 0;
}

bool UnpackAvatar(uint32_t code, AvatarParts* out, const AvatarCounts* counts) {
	if(code == AVATAR_NONE)
		return false;
	AvatarParts parts;
	for(int c = 0; c < AVATAR_CATEGORY_COUNT; ++c) {
		uint32_t v = (code >> (4 * c)) & 0xf;
		parts.part[c] = v < AVATAR_MAX_OPTIONS ? (uint8_t)v : 0;
	}
	if(counts)
		ClampAvatar(&parts, *counts);
	*out = parts;
	return true;
}

bool ParseAvatarConfig(const char* text, AvatarParts* out) {
	if(!text || !out)
		return false;
	AvatarParts parts;
	std::string s(text);
	size_t pos = 0;
	for(int c = 0; c < AVATAR_CATEGORY_COUNT; ++c) {
		size_t comma = s.find(',', pos);
		bool last = c == AVATAR_CATEGORY_COUNT - 1;
		if(last != (comma == std::string::npos))
			return false;  // too few or too many values
		std::string item = Trim(s.substr(pos, last ? std::string::npos : comma - pos));
		int v;
		if(!ToInt(item, 0, AVATAR_MAX_OPTIONS - 1, &v))
			return false;
		parts.part[c] = (uint8_t)v;
		pos = comma + 1;
	}
	*out = parts;
	return true;
}

std::string FormatAvatarConfig(const AvatarParts& parts) {
	std::string s;
	for(int c = 0; c < AVATAR_CATEGORY_COUNT; ++c) {
		if(c)
			s += ',';
		s += std::to_string((int)parts.part[c]);
	}
	return s;
}

AvatarParts RandomAvatar(const AvatarCounts& counts, uint32_t seed) {
	uint32_t x = seed ? seed : 0x9e3779b9u;
	auto next = [&x]() {  // xorshift32
		x ^= x << 13;
		x ^= x >> 17;
		x ^= x << 5;
		return x;
	};
	AvatarParts parts;
	for(int c = 0; c < AVATAR_CATEGORY_COUNT; ++c) {
		int n = counts.count[c] > 0 ? counts.count[c] : 1;
		parts.part[c] = (uint8_t)(next() % (uint32_t)n);
	}
	return parts;
}

}
