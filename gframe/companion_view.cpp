#include "companion_view.h"
#include <algorithm>
#include <cmath>
#include <cstdio>
#include "data_manager.h"
#include "image_manager.h"
#include "../ocgcore/common.h"

namespace ygo {

// the light of each stand: crystal teal, stone gold, ember orange, silver moon blue, gold warm white
static const irr::video::SColor kStyleLight[COMPANION_STYLE_COUNT] = {
	irr::video::SColor(255, 80, 255, 225),
	irr::video::SColor(255, 240, 196, 92),
	irr::video::SColor(255, 255, 150, 50),
	irr::video::SColor(255, 160, 214, 255),
	irr::video::SColor(255, 255, 226, 130),
};

static const int kPictureW = 128, kPictureH = 160;   // the arch is 4:5
static const uint32_t kAttackMs = 650;

void CompanionView::Request(int slot, uint32_t code, int style) {
	if(slot < 0 || slot >= COMPANION_SLOTS)
		return;
	std::lock_guard<std::mutex> lock(mutex_);
	pending_code_[slot] = code;
	pending_style_[slot] = ClampCompanionStyle(style);
	has_pending_[slot] = true;
}

void CompanionView::PlayAttack(int slot, uint32_t now_ms) {
	if(slot < 0 || slot >= COMPANION_SLOTS)
		return;
	std::lock_guard<std::mutex> lock(mutex_);
	pending_attack_[slot] = now_ms;
	has_attack_[slot] = true;
}

void CompanionView::LoadArt(irr::video::IVideoDriver* driver) {
	if(loaded_)
		return;
	loaded_ = true;
	char path[64];
	for(int i = 0; i < COMPANION_STYLE_COUNT; ++i) {
		std::snprintf(path, sizeof path, "textures/companion/pedestal_%d.png", i);
		pedestal_[i] = driver->getTexture(path);
	}
	frame_ = driver->getTexture("textures/companion/frame.png");
	beam_ = driver->getTexture("textures/companion/beam.png");
	glow_ = driver->getTexture("textures/companion/glow.png");
	orb_ = driver->getTexture("textures/companion/orb.png");
	spark_ = driver->getTexture("textures/companion/spark.png");
}

static irr::video::SColor Sample(irr::video::IImage* img, float x, float y) {
	auto size = img->getDimension();
	x = std::max(0.0f, std::min(x, (float)size.Width - 1.001f));
	y = std::max(0.0f, std::min(y, (float)size.Height - 1.001f));
	int x0 = (int)x, y0 = (int)y;
	float fx = x - x0, fy = y - y0;
	irr::video::SColor c00 = img->getPixel(x0, y0), c10 = img->getPixel(x0 + 1, y0);
	irr::video::SColor c01 = img->getPixel(x0, y0 + 1), c11 = img->getPixel(x0 + 1, y0 + 1);
	auto mix = [&](irr::u32 a, irr::u32 b, irr::u32 c, irr::u32 d) {
		float top = a + (b - (float)a) * fx, bottom = c + (d - (float)c) * fx;
		return (irr::u32)std::lround(top + (bottom - top) * fy);
	};
	return irr::video::SColor(255, mix(c00.getRed(), c10.getRed(), c01.getRed(), c11.getRed()),
	                          mix(c00.getGreen(), c10.getGreen(), c01.getGreen(), c11.getGreen()),
	                          mix(c00.getBlue(), c10.getBlue(), c01.getBlue(), c11.getBlue()));
}

// The monster's art cut from the card picture into the arch (a new texture, or nullptr without a picture).
irr::video::ITexture* CompanionView::MakePicture(irr::video::IVideoDriver* driver, int slot, uint32_t code) {
	if(!code)
		return nullptr;
	irr::video::IImage* card = imageManager.GetImage((int)code, 354, 508);
	if(!card)
		return nullptr;
	CardData data{};
	bool pendulum = dataManager.GetData(code, &data) && (data.type & TYPE_PENDULUM);
	ArtRegion region = CardArtRegion(pendulum);
	auto size = card->getDimension();
	float ax = region.x1 * size.Width, ay = region.y1 * size.Height;
	float aw = (region.x2 - region.x1) * size.Width, ah = (region.y2 - region.y1) * size.Height;
	// fill the arch: crop the art's sides (or top and bottom) to 4:5, keeping its middle
	float want = (float)kPictureW / kPictureH;
	if(aw / ah > want) {
		float w = ah * want;
		ax += (aw - w) / 2;
		aw = w;
	} else {
		float h = aw / want;
		ay += (ah - h) * 0.35f;   // keep more of the top: heads are usually there
		ah = h;
	}
	irr::video::IImage* pic = driver->createImage(irr::video::ECF_A8R8G8B8, irr::core::dimension2du(kPictureW, kPictureH));
	for(int y = 0; y < kPictureH; ++y)
		for(int x = 0; x < kPictureW; ++x) {
			irr::video::SColor c = Sample(card, ax + (x + 0.5f) * aw / kPictureW - 0.5f, ay + (y + 0.5f) * ah / kPictureH - 0.5f);
			c.setAlpha(ArchAlpha(x, y, kPictureW, kPictureH));
			pic->setPixel(x, y, c);
		}
	card->drop();
	char name[64];
	std::snprintf(name, sizeof name, "companion/%d/%u", slot, code);
	irr::video::ITexture* tex = driver->addTexture(name, pic);
	pic->drop();
	return tex;
}

void CompanionView::Apply(irr::video::IVideoDriver* driver, int slot) {
	uint32_t code = 0;
	int style = 0;
	bool change = false;
	{
		std::lock_guard<std::mutex> lock(mutex_);
		if(has_pending_[slot]) {
			code = pending_code_[slot];
			style = pending_style_[slot];
			has_pending_[slot] = false;
			change = true;
		}
		if(has_attack_[slot]) {
			slots_[slot].attack_ms = pending_attack_[slot];
			slots_[slot].attacking = true;
			has_attack_[slot] = false;
		}
	}
	if(!change)
		return;
	Slot& s = slots_[slot];
	s.style = style;
	if(s.code == code && (s.art || !code))
		return;
	if(s.art) {
		driver->removeTexture(s.art);
		s.art = nullptr;
	}
	s.code = code;
	s.art = MakePicture(driver, slot, code);
}

static void DrawTinted(irr::video::IVideoDriver* driver, irr::video::ITexture* tex, const irr::core::recti& dest,
                       irr::video::SColor color, const irr::core::recti* clip) {
	if(!tex)
		return;
	auto size = tex->getOriginalSize();
	irr::video::SColor colors[4] = { color, color, color, color };
	driver->draw2DImage(tex, dest, irr::core::recti(0, 0, size.Width, size.Height), clip, colors, true);
}

static irr::video::SColor WithAlpha(irr::video::SColor c, float a) {
	c.setAlpha((irr::u32)std::max(0.0f, std::min(255.0f, a)));
	return c;
}

void CompanionView::Draw(irr::video::IVideoDriver* driver, int slot, uint32_t now_ms, const irr::core::recti& area,
                         const irr::core::recti* clip) {
	if(slot < 0 || slot >= COMPANION_SLOTS || !driver)
		return;
	LoadArt(driver);
	Apply(driver, slot);
	Slot& s = slots_[slot];
	if(!s.code)
		return;
	const float pi = 3.14159265f;
	// idle: a slow float; attack: a hop and a flash
	float t = (now_ms % 3000) / 3000.0f;
	int bob = (int)std::lround(1.5f + 1.5f * std::sin(t * 2 * pi + slot));
	float hop = 0, flash = 0;
	if(s.attacking) {
		uint32_t age = now_ms - s.attack_ms;
		if(age < kAttackMs) {
			float u = (float)age / kAttackMs;
			hop = std::sin(u * pi);
			flash = 1 - u;
		} else {
			s.attacking = false;
		}
	}
	CompanionRect r{ area.UpperLeftCorner.X, area.UpperLeftCorner.Y, area.LowerRightCorner.X, area.LowerRightCorner.Y };
	CompanionLayout l = LayoutCompanion(r, bob);
	int lift = (int)std::lround(hop * l.figure.Height() * 0.18f);
	irr::core::recti figure(l.figure.x1, l.figure.y1 - lift, l.figure.x2, l.figure.y2 - lift);
	irr::core::recti stand(l.pedestal.x1, l.pedestal.y1, l.pedestal.x2, l.pedestal.y2);
	irr::video::SColor light = kStyleLight[s.style];
	float pulse = 0.5f + 0.5f * std::sin(t * 4 * pi);
	int pw = stand.getWidth(), ph = stand.getHeight();
	// the stand, a glow on its top face, then the light rising to the figure
	DrawTinted(driver, pedestal_[s.style], stand, irr::video::SColor(255, 255, 255, 255), clip);
	irr::core::recti top_glow(l.top_x - pw * 2 / 5, l.top_y - ph / 4, l.top_x + pw * 2 / 5, l.top_y + ph / 4);
	DrawTinted(driver, glow_, top_glow, WithAlpha(light, 110 + 60 * pulse + 80 * flash), clip);
	int fw = figure.getWidth(), fh = figure.getHeight();
	irr::core::recti beam(l.top_x - fw * 3 / 5, figure.UpperLeftCorner.Y + fh / 4, l.top_x + fw * 3 / 5, l.top_y + ph / 16);
	DrawTinted(driver, beam_, beam, WithAlpha(light, 120 + 50 * pulse + 80 * flash), clip);
	// the monster (or an orb when its picture is missing), with a soft halo behind it
	irr::core::recti halo(figure.UpperLeftCorner.X - fw / 3, figure.UpperLeftCorner.Y - fh / 5,
	                      figure.LowerRightCorner.X + fw / 3, figure.LowerRightCorner.Y);
	DrawTinted(driver, glow_, halo, WithAlpha(light, 70 + 40 * pulse + 120 * flash), clip);
	if(s.art) {
		irr::u32 v = (irr::u32)std::min(255.0f, 235 + 20 * flash);
		DrawTinted(driver, s.art, figure, irr::video::SColor(255, v, v, v), clip);
		DrawTinted(driver, frame_, figure, WithAlpha(light, 220 + 35 * flash), clip);
	} else {
		int d = std::min(fw, fh) * 3 / 4;
		int cx = l.top_x, cy = figure.LowerRightCorner.Y - d / 2 - fh / 8;
		irr::core::recti orb(cx - d / 2, cy - d / 2, cx + d / 2, cy + d / 2);
		irr::video::SColor tint = light;
		tint.setAlpha(255);
		DrawTinted(driver, orb_, orb, tint, clip);
	}
	// a few sparks rising from the stand
	for(int i = 0; i < 4; ++i) {
		float u = std::fmod(t * 1.5f + i * 0.25f, 1.0f);
		float x = l.top_x + std::sin((u + i) * 2 * pi) * pw * 0.28f;
		float y = l.top_y - u * (l.top_y - figure.UpperLeftCorner.Y);
		int size = std::max(2, pw / 40);
		irr::core::recti dot((int)x - size, (int)y - size, (int)x + size, (int)y + size);
		DrawTinted(driver, spark_, dot, WithAlpha(light, 230 * (1 - u)), clip);
	}
}

CompanionElement::CompanionElement(irr::gui::IGUIEnvironment* env, irr::gui::IGUIElement* parent, irr::s32 id,
                                   const irr::core::recti& rect, CompanionView* view, irr::IrrlichtDevice* device)
	: IGUIElement(irr::gui::EGUIET_ELEMENT, env, parent, id, rect), view_(view), device_(device) {
}

void CompanionElement::draw() {
	if(!IsVisible)
		return;
	irr::video::IVideoDriver* driver = Environment->getVideoDriver();
	const irr::core::recti& r = AbsoluteRect;
	const irr::core::recti* clip = &AbsoluteClippingRect;
	// a dark night-blue stage, lighter at the bottom
	driver->draw2DRectangle(r, 0xff10182c, 0xff10182c, 0xff243458, 0xff243458, clip);
	int margin = r.getWidth() / 12;
	irr::core::recti inner(r.UpperLeftCorner.X + margin, r.UpperLeftCorner.Y + margin, r.LowerRightCorner.X - margin,
	                       r.LowerRightCorner.Y - margin / 2);
	view_->Draw(driver, COMPANION_SLOT_PREVIEW, device_->getTimer()->getTime(), inner, clip);
	IGUIElement::draw();
}

}
