// Tests for the companion monster's data: where it is drawn, the arched picture and the saved values.
// Build and run from the repo root:
//   g++ -std=c++14 -Wall -I gframe -o /tmp/companion_test tools/tests/companion_test.cpp gframe/companion_data.cpp && /tmp/companion_test
#include <cstdio>
#include <initializer_list>
#include "companion_data.h"

static int failures = 0;
#define CHECK(cond) do { if(!(cond)) { std::printf("FAIL line %d: %s\n", __LINE__, #cond); ++failures; } } while(0)

using namespace ygo;

static bool Inside(const CompanionRect& in, const CompanionRect& out) {
	return in.x1 >= out.x1 && in.y1 >= out.y1 && in.x2 <= out.x2 && in.y2 <= out.y2;
}
static bool Overlaps(const CompanionRect& a, const CompanionRect& b) {
	return a.x1 < b.x2 && b.x1 < a.x2 && a.y1 < b.y2 && b.y1 < a.y2;
}

int main() {
	// card zones and piles on the 1024 x 640 layout (both field layouts), and the characters
	const CompanionRect zones[] = {
		{ 451, 171, 509, 210 },  // opponent's Deck
		{ 433, 214, 496, 259 },  // opponent's GY
		{ 413, 263, 482, 315 },  // opponent's banished
		{ 345, 263, 419, 315 },  // opponent's banished (new layout)
		{ 829, 171, 885, 210 },  // opponent's Extra Deck
		{ 840, 214, 901, 259 },  // opponent's Field Zone
		{ 852, 263, 919, 315 },  // opponent's Field Zone (new layout)
		{ 489, 236, 844, 284 },  // opponent's Monster Zones
		{ 449, 360, 877, 429 },  // my Monster Zones
		{ 867, 325, 942, 388 },  // my banished
		{ 935, 325, 1016, 388 }, // my banished (new layout)
		{ 386, 325, 464, 388 },  // my Field Zone (new layout)
		{ 300, 175, 455, 395 },  // my character (its head reaches above its box)
		{ 895, 50, 1020, 210 },  // opponent's character
		{ 689, 0, 992, 103 },    // opponent's profile panel with a frame
	};
	for(int panel : { 51, 103 }) {
		CompanionRect mine = CompanionAreaMine(panel);
		CHECK(mine.Height() >= 40);
		CHECK(mine.y1 >= panel + 4);
		CHECK(!Overlaps(mine, CompanionRect{ 327, 0, 630, panel }));  // my profile panel
		for(const auto& z : zones)
			CHECK(!Overlaps(mine, z));
	}
	CompanionRect opp = CompanionAreaOpponent();
	for(const auto& z : zones)
		CHECK(!Overlaps(opp, z));
	CHECK(opp.x2 <= 1024 && opp.y2 <= 640);

	// the stand and figure stay inside the area, whatever the bob
	for(int panel : { 0, 51, 103, 160 }) {
		CompanionRect areas[] = { CompanionAreaMine(panel), CompanionAreaOpponent() };
		for(const auto& area : areas) {
			for(int bob = -5; bob <= 8; ++bob) {
				CompanionLayout l = LayoutCompanion(area, bob);
				CHECK(Inside(l.pedestal, area));
				CHECK(Inside(l.figure, area));
				CHECK(l.figure.Width() > 0 && l.figure.Height() > 0);
				CHECK(l.pedestal.Width() == 2 * l.pedestal.Height() || l.pedestal.Width() == 2 * l.pedestal.Height() + 1);
				CHECK(l.top_y > l.pedestal.y1 && l.top_y < l.pedestal.y2);
				CHECK(l.figure.y2 <= l.pedestal.y2);
			}
		}
	}
	// bob lifts the figure, at most 3 pixels
	CompanionLayout still = LayoutCompanion(CompanionAreaOpponent(), 0);
	CompanionLayout up = LayoutCompanion(CompanionAreaOpponent(), 2);
	CompanionLayout high = LayoutCompanion(CompanionAreaOpponent(), 50);
	CHECK(up.figure.y2 == still.figure.y2 - 2);
	CHECK(high.figure.y2 == still.figure.y2 - 3);

	// the art box is inside the card and the Pendulum box is wider
	for(bool p : { false, true }) {
		ArtRegion r = CardArtRegion(p);
		CHECK(r.x1 > 0 && r.y1 > 0 && r.x2 < 1 && r.y2 < 1 && r.x1 < r.x2 && r.y1 < r.y2);
	}
	CHECK(CardArtRegion(true).x2 - CardArtRegion(true).x1 > CardArtRegion(false).x2 - CardArtRegion(false).x1);

	// arch: solid middle, clear corners and edges, faded bottom, nothing outside
	CHECK(ArchAlpha(64, 80, 128, 160) == 255);
	CHECK(ArchAlpha(0, 0, 128, 160) == 0);
	CHECK(ArchAlpha(127, 0, 128, 160) == 0);
	CHECK(ArchAlpha(64, 159, 128, 160) < 10);
	CHECK(ArchAlpha(64, 120, 128, 160) > ArchAlpha(64, 150, 128, 160));
	CHECK(ArchAlpha(-1, 10, 128, 160) == 0 && ArchAlpha(10, 160, 128, 160) == 0 && ArchAlpha(1, 1, 0, 0) == 0);
	for(int x = 0; x < 64; ++x)  // the same on both sides
		CHECK(ArchAlpha(x, 30, 128, 160) == ArchAlpha(127 - x, 30, 128, 160));

	// saved values
	CHECK(ClampCompanionStyle(0) == 0 && ClampCompanionStyle(2) == 2 && ClampCompanionStyle(4) == 4);
	CHECK(ClampCompanionStyle(COMPANION_STYLE_COUNT) == 0 && ClampCompanionStyle(-1) == 0);
	// stand names: 1581..1583, then 1588.. (1584..1587 are other texts of the window)
	CHECK(CompanionStyleString(0) == 1581 && CompanionStyleString(2) == 1583);
	CHECK(CompanionStyleString(3) == 1588 && CompanionStyleString(4) == 1589);
	CHECK(ParseCompanionCode("89631139") == 89631139u);
	CHECK(ParseCompanionCode("0") == 0u);
	CHECK(ParseCompanionCode("") == COMPANION_DEFAULT_CODE);
	CHECK(ParseCompanionCode("abc") == COMPANION_DEFAULT_CODE);
	CHECK(ParseCompanionCode("-5") == COMPANION_DEFAULT_CODE);
	CHECK(ParseCompanionCode("99999999999") == COMPANION_DEFAULT_CODE);
	CHECK(ParseCompanionCode(nullptr) == COMPANION_DEFAULT_CODE);

	// the stand pictures exist for every style
	for(int i = 0; i < COMPANION_STYLE_COUNT; ++i) {
		char path[64];
		std::snprintf(path, sizeof path, "textures/companion/pedestal_%d.png", i);
		FILE* fp = std::fopen(path, "rb");
		CHECK(fp != nullptr);
		if(fp) {
			unsigned char head[24];
			CHECK(std::fread(head, 1, 24, fp) == 24);
			std::fclose(fp);
			int w = head[16] << 24 | head[17] << 16 | head[18] << 8 | head[19];
			int h = head[20] << 24 | head[21] << 16 | head[22] << 8 | head[23];
			CHECK(w == PEDESTAL_W && h == PEDESTAL_H);
		}
	}

	if(failures) {
		std::printf("%d check(s) failed\n", failures);
		return 1;
	}
	std::printf("companion data: all checks passed\n");
	return 0;
}
