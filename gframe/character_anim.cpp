#include "character_anim.h"
#include <cstdlib>
#include <cstring>
#include <map>
#include <sstream>

namespace ygo {

int CharacterFrame(int frames, int fps, uint32_t elapsed_ms, bool loop) {
	if(frames <= 0 || fps <= 0)
		return -1;
	uint64_t index = (uint64_t)elapsed_ms * (uint64_t)fps / 1000;
	if(loop)
		return (int)(index % (uint64_t)frames);
	return index < (uint64_t)frames ? (int)index : -1;
}

uint32_t CharacterDurationMs(int frames, int fps) {
	if(frames <= 0 || fps <= 0)
		return 0;
	return (uint32_t)(((uint64_t)frames * 1000 + fps - 1) / fps);
}

bool ParseCharacterConf(const char* text, CharacterInfo* out) {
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
		auto trim = [](std::string s) {
			const char* ws = " \t\r\n";
			s.erase(0, s.find_first_not_of(ws));
			s.erase(s.find_last_not_of(ws) + 1);
			return s;
		};
		kv[trim(line.substr(0, eq))] = trim(line.substr(eq + 1));
	}
	auto num = [&](const char* key, int* v) {
		auto it = kv.find(key);
		if(it == kv.end())
			return false;
		char* end = nullptr;
		long n = std::strtol(it->second.c_str(), &end, 10);
		if(end == it->second.c_str() || *end || n <= 0 || n > 100000)
			return false;
		*v = (int)n;
		return true;
	};
	CharacterInfo info;
	auto name = kv.find("name");
	if(name == kv.end() || name->second.empty())
		return false;
	if(!num("frame_width", &info.frame_w) || !num("frame_height", &info.frame_h) || !num("fps", &info.fps) || !num("columns", &info.columns)
	   || !num("idle_frames", &info.idle_frames) || !num("attack_frames", &info.attack_frames))
		return false;
	// names are plain ASCII/UTF-8 text; widen byte by byte (our names are ASCII)
	info.name.assign(name->second.begin(), name->second.end());
	*out = info;
	return true;
}

FramePos FrameRect(const CharacterInfo& info, int index) {
	FramePos p;
	if(info.columns <= 0 || index < 0)
		return p;
	p.x = (index % info.columns) * info.frame_w;
	p.y = (index / info.columns) * info.frame_h;
	return p;
}

const char* CharacterFolder(uint8_t id) {
	switch(id) {
	case 1: return "kai";
	case 2: return "nyra";
	default: return nullptr;
	}
}

std::string CharacterVoicePath(uint8_t id, const char* lang, const char* event) {
	const char* folder = CharacterFolder(id);
	if(!folder || !event || !*event)
		return std::string();
	std::string code = lang ? lang : "";
	bool safe = !code.empty() && code.size() <= 7;
	for(char c : code)
		if(c < 'a' || c > 'z')
			safe = false;
	if(!safe)
		code = "en";
	return std::string("./characters/") + folder + "/voice/" + code + "/" + event + ".mp3";
}

const char* PositionVoiceEvent(uint32_t previous, uint32_t current) {
	const uint32_t attack = 0x3, defense = 0xc;
	if((previous & attack) && (current & defense))
		return "defense";
	if((previous & defense) && (current & attack))
		return "attack_mode";
	return nullptr;
}

bool VoiceInterrupts(const char* event) {
	return event && (!std::strcmp(event, "attack") || !std::strcmp(event, "direct"));
}

void CharacterClock::PlayAttack(int side, uint32_t now_ms) {
	if(side < 0 || side > 1)
		return;
	attacking_[side] = true;
	attack_start_[side] = now_ms;
}

CharacterClock::FrameRef CharacterClock::Frame(int side, uint32_t now_ms, int idle_frames, int attack_frames, int fps) const {
	FrameRef ref;
	if(side < 0 || side > 1)
		return ref;
	uint32_t idle_since = 0;
	if(attacking_[side] && now_ms >= attack_start_[side]) {
		uint32_t elapsed = now_ms - attack_start_[side];
		int f = CharacterFrame(attack_frames, fps, elapsed, false);
		if(f >= 0) {
			ref.attack = true;
			ref.index = f;
			return ref;
		}
		// idle starts again from its first frame when the attack ends
		idle_since = attack_start_[side] + CharacterDurationMs(attack_frames, fps);
	}
	int f = CharacterFrame(idle_frames, fps, now_ms - idle_since, true);
	ref.index = f < 0 ? 0 : f;
	return ref;
}

}
