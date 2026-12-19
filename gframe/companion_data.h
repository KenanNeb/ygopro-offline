#ifndef COMPANION_DATA_H
#define COMPANION_DATA_H

#include <cstdint>

namespace ygo {

// The companion monster: a card the duelist picks, shown as a little figure on a stand beside the field
// (main menu > Companion). This file holds the parts that need no graphics, so tests can check them.

// textures/companion/pedestal_<n>.png: 0 crystal, 1 stone, 2 ember, 3 silver, 4 gold (3 and 4 are won in story mode)
constexpr int COMPANION_STYLE_COUNT = 5;
constexpr uint32_t COMPANION_DEFAULT_CODE = 40640057;  // Kuriboh, until the player picks another card
constexpr int COMPANION_STRING_MENU = 1576;       // strings.conf: main menu button, then the window's texts
constexpr int COMPANION_STRING_TITLE = 1577;
constexpr int COMPANION_STRING_SEARCH = 1578;
constexpr int COMPANION_STRING_NONE = 1579;
constexpr int COMPANION_STRING_STYLE = 1580;      // 1580 "Stand:", 1581.. the stand names
constexpr int COMPANION_STRING_SHOW = 1584;
constexpr int COMPANION_STRING_HINT = 1585;
constexpr int COMPANION_STRING_FOUND = 1586;      // "%d monsters"
constexpr int COMPANION_STRING_NO_PICTURE = 1587;

// The stand pictures are 256 x 128; the monster stands on the middle of the top face.
constexpr int PEDESTAL_W = 256;
constexpr int PEDESTAL_H = 128;
constexpr int PEDESTAL_TOP_Y = 40;

struct CompanionRect {
	int x1{}, y1{}, x2{}, y2{};
	int Width() const { return x2 - x1; }
	int Height() const { return y2 - y1; }
};

// Where the two companions go, in the 1024 x 640 layout the game scales to the window:
// mine above my character on the left (under the top-left profile panel, whose bottom is `panel_bottom_me`),
// the opponent's under the opponent's character on the right. Both stay clear of every card zone and pile.
CompanionRect CompanionAreaMine(int panel_bottom_me);
CompanionRect CompanionAreaOpponent();

// The parts of one companion inside its area: the stand at the bottom, the arched picture above it.
struct CompanionLayout {
	CompanionRect pedestal;
	CompanionRect figure;
	int top_x{}, top_y{};   // middle of the stand's top face
};
// `bob` (pixels, may be negative) lifts the figure for the idle animation; it never leaves the area.
CompanionLayout LayoutCompanion(const CompanionRect& area, int bob);

// The picture of a card's monster: the part of the full card picture, as fractions of its width and height.
struct ArtRegion {
	float x1, y1, x2, y2;
};
ArtRegion CardArtRegion(bool pendulum);

// Opacity (0..255) of a pixel of the arched picture (w x h): a round top, straight sides,
// a soft edge, and a bottom that fades out as if the monster rose out of the light.
uint8_t ArchAlpha(int x, int y, int w, int h);

// strings.conf id of a stand's name: 1581..1583 for the first three, 1588.. for the later ones.
int CompanionStyleString(int style);

// system.conf values; anything out of range falls back to the default.
int ClampCompanionStyle(int style);
uint32_t ParseCompanionCode(const char* text);

}

#endif
