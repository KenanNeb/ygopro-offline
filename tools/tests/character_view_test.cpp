// Tests for the character animation logic (no window needed).
// Build and run from the repo root:
//   g++ -std=c++17 -I gframe -I irrlicht/include -o /tmp/character_view_test tools/tests/character_view_test.cpp gframe/character_anim.cpp && /tmp/character_view_test
#include <cstdio>
#include <cstring>
#include "character_anim.h"

static int failures = 0;
#define CHECK(cond) do { if(!(cond)) { std::printf("FAIL line %d: %s\n", __LINE__, #cond); ++failures; } } while(0)

int main() {
	using namespace ygo;
	// looping idle: 48 frames at 24 fps
	CHECK(CharacterFrame(48, 24, 0, true) == 0);
	CHECK(CharacterFrame(48, 24, 1000, true) == 24);
	CHECK(CharacterFrame(48, 24, 2000, true) == 0);
	CHECK(CharacterFrame(48, 24, 2042, true) == 1);
	// one-shot attack: 29 frames
	CHECK(CharacterFrame(29, 24, 1000, false) == 24);
	CHECK(CharacterFrame(29, 24, 1300, false) == -1);
	// bad input never divides by zero
	CHECK(CharacterFrame(0, 24, 500, true) == -1);
	CHECK(CharacterFrame(10, 0, 500, true) == -1);

	CharacterInfo info;
	const char* good = "name = Kai Valen\nframe_width = 320\nframe_height = 400\nfps = 24\ncolumns = 8\nidle_frames = 48\nattack_frames = 29\n";
	CHECK(ParseCharacterConf(good, &info));
	CHECK(info.name == L"Kai Valen");
	CHECK(info.frame_w == 320 && info.frame_h == 400 && info.fps == 24);
	CHECK(info.idle_frames == 48 && info.attack_frames == 29);
	CHECK(info.columns == 8);
	// frame 9 is in the second row, second column
	CHECK(FrameRect(info, 9).x == 320 && FrameRect(info, 9).y == 400);
	CHECK(!ParseCharacterConf("name = X\nframe_width = 320\nframe_height = 400\nfps = 24\nidle_frames = 48\nattack_frames = 29\n", &info));
	CHECK(!ParseCharacterConf("name = X\nframe_width = 320\nframe_height = 400\nfps = 0\ncolumns = 8\nidle_frames = 48\nattack_frames = 29\n", &info));
	CHECK(!ParseCharacterConf("name = X\nframe_width = 320\nframe_height = 400\nfps = 24\ncolumns = 8\nattack_frames = 29\n", &info));
	CHECK(!ParseCharacterConf("", &info));

	CHECK(std::strcmp(CharacterFolder(1), "kai") == 0);
	CHECK(std::strcmp(CharacterFolder(2), "nyra") == 0);
	CHECK(CharacterFolder(0) == nullptr);
	CHECK(CharacterFolder(3) == nullptr);

	// attack timing per side: a second attack restarts the animation
	CharacterClock clock;
	CHECK(clock.Frame(0, 100, 48, 29, 24).attack == false);
	clock.PlayAttack(0, 1000);
	clock.PlayAttack(0, 1500);
	auto f = clock.Frame(0, 1600, 48, 29, 24);
	CHECK(f.attack && f.index == CharacterFrame(29, 24, 100, false));
	// after the attack ends, idle resumes from frame 0
	auto g = clock.Frame(0, 1500 + 1300, 48, 29, 24);
	CHECK(!g.attack && g.index == CharacterFrame(48, 24, 1300 - 1209, true));
	// the other side is not affected
	CHECK(clock.Frame(1, 1600, 48, 29, 24).attack == false);

	// voice lines: characters/<folder>/voice/<lang>/<event>.mp3
	CHECK(CharacterVoicePath(1, "az", "direct") == "./characters/kai/voice/az/direct.mp3");
	CHECK(CharacterVoicePath(2, "ru", "defense") == "./characters/nyra/voice/ru/defense.mp3");
	CHECK(CharacterVoicePath(0, "az", "direct").empty());
	CHECK(CharacterVoicePath(1, "", "direct") == "./characters/kai/voice/en/direct.mp3");
	CHECK(CharacterVoicePath(1, "../x", "direct") == "./characters/kai/voice/en/direct.mp3");
	// which line a position change says (POS_FACEUP_ATTACK 0x1, POS_FACEDOWN_ATTACK 0x2, POS_FACEUP_DEFENSE 0x4, POS_FACEDOWN_DEFENSE 0x8)
	CHECK(std::strcmp(PositionVoiceEvent(0x1, 0x4), "defense") == 0);
	CHECK(std::strcmp(PositionVoiceEvent(0x1, 0x8), "defense") == 0);
	CHECK(std::strcmp(PositionVoiceEvent(0x4, 0x1), "attack_mode") == 0);
	CHECK(std::strcmp(PositionVoiceEvent(0x8, 0x1), "attack_mode") == 0);
	CHECK(PositionVoiceEvent(0x4, 0x8) == nullptr);   // defense to defense: silent
	CHECK(PositionVoiceEvent(0x1, 0x2) == nullptr);   // attack to attack: silent
	// attacks cut off a line still playing; position lines wait their turn (no spam from mass changes)
	CHECK(VoiceInterrupts("attack") && VoiceInterrupts("direct"));
	CHECK(!VoiceInterrupts("defense") && !VoiceInterrupts("attack_mode") && !VoiceInterrupts(nullptr));
	if(failures == 0)
		std::printf("ALL PASSED\n");
	return failures ? 1 : 0;
}
