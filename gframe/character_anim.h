#ifndef CHARACTER_ANIM_H
#define CHARACTER_ANIM_H

#include <cstdint>
#include <string>

namespace ygo {

// Which frame of an animation to show after elapsed_ms.
// Looping animations wrap around; a one-shot animation returns -1 once it has finished.
// Returns -1 for invalid input (no frames, fps <= 0).
int CharacterFrame(int frames, int fps, uint32_t elapsed_ms, bool loop);

// Length of a one-shot animation in milliseconds (rounded up).
uint32_t CharacterDurationMs(int frames, int fps);

struct CharacterInfo {
	std::wstring name;
	int frame_w{}, frame_h{}, fps{}, columns{}, idle_frames{}, attack_frames{};
};

// Top-left pixel of frame `index` in a sprite sheet laid out as a grid of info.columns frames per row.
struct FramePos { int x{}, y{}; };
FramePos FrameRect(const CharacterInfo& info, int index);

// Parses characters/<id>/character.conf ("key = value" lines). False when a key is missing or invalid.
bool ParseCharacterConf(const char* text, CharacterInfo* out);

// Folder name under characters/ for a character id: 1 -> "kai", 2 -> "nyra", otherwise nullptr.
const char* CharacterFolder(uint8_t id);

// Voice line file of a character: ./characters/<folder>/voice/<lang>/<event>.mp3.
// Unknown or unsafe language codes fall back to "en"; empty for an unknown character.
std::string CharacterVoicePath(uint8_t id, const char* lang, const char* event);

// Voice event for a monster changing position from `previous` to `current`:
// "defense" when it leaves attack position, "attack_mode" when it leaves defense, otherwise nullptr.
const char* PositionVoiceEvent(uint32_t previous, uint32_t current);

// True when a voice line for `event` should cut off the character's line still playing
// (attacks); false when it should be skipped instead (position changes, which can come in bursts).
bool VoiceInterrupts(const char* event);

// Attack timing of both sides (0 = you, 1 = opponent).
class CharacterClock {
public:
	struct FrameRef {
		bool attack{};  // true: index is a frame of the attack sheet, false: of the idle sheet
		int index{};
	};
	void PlayAttack(int side, uint32_t now_ms);
	FrameRef Frame(int side, uint32_t now_ms, int idle_frames, int attack_frames, int fps) const;
private:
	bool attacking_[2]{};
	uint32_t attack_start_[2]{};
};

}

#endif
