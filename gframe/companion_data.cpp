#include "companion_data.h"
#include <algorithm>
#include <cmath>
#include <cstdlib>

namespace ygo {

// Measured on the 1024 x 640 layout (the field's zones projected by the camera in Game::MainLoop):
// the opponent's Deck starts at x 451, my character's head reaches up to y 175, the opponent's
// Field Zone ends at x 919 and my banished pile (old field layout) starts at y 325.
CompanionRect CompanionAreaMine(int panel_bottom_me) {
	CompanionRect r;
	r.x1 = 300;
	r.x2 = 445;
	r.y1 = std::max(panel_bottom_me + 4, 40);
	r.y2 = 172;
	if(r.y1 > r.y2 - 40)
		r.y1 = r.y2 - 40;
	return r;
}

CompanionRect CompanionAreaOpponent() {
	CompanionRect r;
	r.x1 = 926;
	r.x2 = 1022;
	r.y1 = 214;
	r.y2 = 322;
	return r;
}

static const int kBobRoom = 3;

CompanionLayout LayoutCompanion(const CompanionRect& area, int bob) {
	CompanionLayout l;
	int w = std::max(area.Width(), 1), h = std::max(area.Height(), 1);
	// the stand is half as tall as it is wide; stand and figure together are about 1.18 stand widths tall
	int pw = (int)std::min({ w * 0.96f, h / 1.18f, 220.0f });
	pw = std::max(pw, 8);
	int ph = pw / 2;
	int cx = area.x1 + w / 2;
	l.pedestal.x1 = cx - pw / 2;
	l.pedestal.x2 = l.pedestal.x1 + pw;
	l.pedestal.y2 = area.y2;
	l.pedestal.y1 = area.y2 - ph;
	l.top_x = cx;
	l.top_y = l.pedestal.y1 + ph * PEDESTAL_TOP_Y / PEDESTAL_H;
	int bottom = l.top_y + ph / 16;            // the figure's lower edge sinks a little into the top face
	int fh = std::min((int)(pw * 0.8f), bottom - area.y1 - kBobRoom);
	fh = std::max(fh, 4);
	int fw = fh * 4 / 5;
	bob = std::max(0, std::min(bob, kBobRoom));
	l.figure.x1 = cx - fw / 2;
	l.figure.x2 = l.figure.x1 + fw;
	l.figure.y2 = bottom - bob;
	l.figure.y1 = l.figure.y2 - fh;
	return l;
}

ArtRegion CardArtRegion(bool pendulum) {
	// measured on the usual card layout (a 400 x 580 picture): the art box is 49..351 x 106..408,
	// a Pendulum card's wider box is 27..373 x 103..360
	if(pendulum)
		return ArtRegion{ 0.07f, 0.18f, 0.93f, 0.62f };
	return ArtRegion{ 0.1225f, 0.183f, 0.8775f, 0.703f };
}

uint8_t ArchAlpha(int x, int y, int w, int h) {
	if(w <= 0 || h <= 0 || x < 0 || y < 0 || x >= w || y >= h)
		return 0;
	float px = x + 0.5f, py = y + 0.5f;
	float r = w / 2.0f;
	// distance inside the outline (negative outside)
	float inside = std::min(px, w - px);
	if(py < r) {
		float d = std::sqrt((px - r) * (px - r) + (py - r) * (py - r));
		inside = std::min(inside, r - d);
	}
	float a = std::max(0.0f, std::min(1.0f, inside / 1.5f));
	// the lowest 30% fades out
	float fade_from = h * 0.70f;
	if(py > fade_from) {
		float t = (py - fade_from) / (h - fade_from);
		t = std::min(1.0f, t);
		a *= 1.0f - t * t * (3 - 2 * t);
	}
	return (uint8_t)std::lround(a * 255);
}

int CompanionStyleString(int style) {
	style = ClampCompanionStyle(style);
	return style < 3 ? COMPANION_STRING_STYLE + 1 + style : 1588 + (style - 3);
}

int ClampCompanionStyle(int style) {
	return (style >= 0 && style < COMPANION_STYLE_COUNT) ? style : 0;
}

uint32_t ParseCompanionCode(const char* text) {
	if(!text)
		return COMPANION_DEFAULT_CODE;
	char* end = nullptr;
	long long v = std::strtoll(text, &end, 10);
	if(end == text || v < 0 || v > 0xffffffffLL)
		return COMPANION_DEFAULT_CODE;
	return (uint32_t)v;
}

}
