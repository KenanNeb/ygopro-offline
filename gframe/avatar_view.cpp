#include "avatar_view.h"
#include <algorithm>
#include <cstdio>
#include <string>
#include "file_system.h"

namespace ygo {

static bool ReadSmallFile(const char* path, std::string* out) {
	FILE* fp = myfopen(path, "rb");
	if(!fp)
		return false;
	char buf[4096];
	size_t n;
	out->clear();
	while((n = std::fread(buf, 1, sizeof buf, fp)) > 0 && out->size() < 65536)
		out->append(buf, n);
	std::fclose(fp);
	return true;
}

static bool FileExists(const char* path) {
	FILE* fp = myfopen(path, "rb");
	if(!fp)
		return false;
	std::fclose(fp);
	return true;
}

bool AvatarArt::Load(irr::video::IVideoDriver* driver) {
	driver_ = driver;
	cache_.clear();
	std::string text;
	ready_ = driver && ReadSmallFile("textures/avatar/parts.conf", &text) && ParseAvatarParts(text.c_str(), &counts_);
	check_ = ready_ && FileExists("textures/avatar/check.png") ? driver->getTexture("textures/avatar/check.png") : nullptr;
	return ready_;
}

irr::video::ITexture* AvatarArt::Layer(int category, int option, bool back) {
	const char* folder = AvatarCategoryFolder(category);
	if(!ready_ || !folder || option < 0 || option >= counts_.count[category])
		return nullptr;
	if(option == 0 && AvatarHasNone(category))
		return nullptr;
	int key = (category * 32 + option) * 2 + (back ? 1 : 0);
	auto it = cache_.find(key);
	if(it != cache_.end())
		return it->second;
	char path[128];
	std::snprintf(path, sizeof path, back ? "textures/avatar/%s/%d_back.png" : "textures/avatar/%s/%d.png", folder, option);
	// most parts have no back picture: look before asking the driver, which logs every missing file
	irr::video::ITexture* tex = FileExists(path) ? driver_->getTexture(path) : nullptr;
	cache_[key] = tex;
	return tex;
}

void AvatarArt::Draw(irr::video::IVideoDriver* driver, const AvatarParts& parts, const irr::core::recti& dest, bool closeup,
                     const irr::core::recti* clip, bool mirror, irr::video::SColor color) {
	if(!ready_ || !driver || dest.getWidth() <= 0 || dest.getHeight() <= 0)
		return;
	const int cw = counts_.canvas_w, ch = counts_.canvas_h;
	// close up: the head (the canvas is 256 x 512, the head lies in the top third)
	irr::core::recti src = closeup ? irr::core::recti(cw * 52 / 256, 0, cw * 204 / 256, ch * 180 / 512) : irr::core::recti(0, 0, cw, ch);
	float scale = std::min((float)dest.getWidth() / src.getWidth(), (float)dest.getHeight() / src.getHeight());
	int w = (int)(src.getWidth() * scale), h = (int)(src.getHeight() * scale);
	int x = dest.UpperLeftCorner.X + (dest.getWidth() - w) / 2;
	int y = closeup ? dest.UpperLeftCorner.Y + (dest.getHeight() - h) / 2 : dest.LowerRightCorner.Y - h;
	irr::core::recti to(x, y, x + w, y + h);
	irr::core::recti from = src;
	if(mirror)
		from = irr::core::recti(src.LowerRightCorner.X, src.UpperLeftCorner.Y, src.UpperLeftCorner.X, src.LowerRightCorner.Y);
	irr::video::SColor colors[4] = { color, color, color, color };
	for(const auto& layer : kAvatarLayers) {
		irr::video::ITexture* tex = Layer(layer.category, parts.part[layer.category], layer.back);
		if(!tex)
			continue;
		// the pictures may have been made at another size than the canvas: map canvas pixels to texture pixels
		auto ts = tex->getOriginalSize();
		irr::core::recti f(from.UpperLeftCorner.X * (irr::s32)ts.Width / cw, from.UpperLeftCorner.Y * (irr::s32)ts.Height / ch,
		                   from.LowerRightCorner.X * (irr::s32)ts.Width / cw, from.LowerRightCorner.Y * (irr::s32)ts.Height / ch);
		driver->draw2DImage(tex, to, f, clip, colors, true);
	}
}

AvatarElement::AvatarElement(irr::gui::IGUIEnvironment* env, irr::gui::IGUIElement* parent, irr::s32 id,
                             const irr::core::recti& rect, AvatarArt* art, bool clickable)
	: IGUIElement(irr::gui::EGUIET_ELEMENT, env, parent, id, rect), art_(art), clickable_(clickable) {
	setTabStop(clickable);
}

void AvatarElement::draw() {
	if(!IsVisible)
		return;
	irr::video::IVideoDriver* driver = Environment->getVideoDriver();
	const irr::core::recti& r = AbsoluteRect;
	const irr::core::recti* clip = &AbsoluteClippingRect;
	// blue panel, lighter at the top
	driver->draw2DRectangle(r, 0xff4a62d8, 0xff4a62d8, 0xff2a3aa0, 0xff2a3aa0, clip);
	bool hovered = clickable_ && Environment->getHovered() == this;
	irr::video::SColor edge = selected_ ? irr::video::SColor(0xfff2c94c) : hovered ? irr::video::SColor(0xffc8d4ff) : irr::video::SColor(0xff1a2260);
	int thick = selected_ ? 3 : 1;
	// outlines take no clipping rectangle: skip them while the window is fading in or out
	if(!clip->isPointInside(r.UpperLeftCorner) || !clip->isPointInside(r.LowerRightCorner - irr::core::position2di(1, 1)))
		thick = 0;
	for(int i = 0; i < thick; ++i)
		driver->draw2DRectangleOutline(irr::core::recti(r.UpperLeftCorner.X + i, r.UpperLeftCorner.Y + i, r.LowerRightCorner.X - i - 1, r.LowerRightCorner.Y - i - 1), edge);
	if(art_) {
		irr::s32 pad = std::max(3, r.getHeight() / 40);
		irr::core::recti inner(r.UpperLeftCorner.X + pad, r.UpperLeftCorner.Y + pad, r.LowerRightCorner.X - pad, r.LowerRightCorner.Y - pad);
		art_->Draw(driver, parts_, inner, closeup_, clip, false,
		           locked_ ? irr::video::SColor(255, 70, 70, 90) : irr::video::SColor(255, 255, 255, 255));
		if(selected_ && art_->Check()) {
			irr::s32 s = std::min(24, r.getWidth() / 4);
			irr::core::recti mark(r.LowerRightCorner.X - s - 5, r.UpperLeftCorner.Y + 5, r.LowerRightCorner.X - 5, r.UpperLeftCorner.Y + 5 + s);
			auto cs = art_->Check()->getOriginalSize();
			driver->draw2DImage(art_->Check(), mark, irr::core::recti(0, 0, cs.Width, cs.Height), clip, nullptr, true);
		}
	}
	IGUIElement::draw();
}

bool AvatarElement::OnEvent(const irr::SEvent& event) {
	if(clickable_ && isEnabled() && event.EventType == irr::EET_MOUSE_INPUT_EVENT) {
		if(event.MouseInput.Event == irr::EMIE_LMOUSE_PRESSED_DOWN) {
			Environment->setFocus(this);
			return true;
		}
		if(event.MouseInput.Event == irr::EMIE_LMOUSE_LEFT_UP) {
			bool inside = isPointInside(irr::core::position2di(event.MouseInput.X, event.MouseInput.Y));
			Environment->removeFocus(this);
			if(inside && Parent) {
				irr::SEvent click;
				click.EventType = irr::EET_GUI_EVENT;
				click.GUIEvent.Caller = this;
				click.GUIEvent.Element = nullptr;
				click.GUIEvent.EventType = irr::gui::EGET_BUTTON_CLICKED;
				Parent->OnEvent(click);
			}
			return true;
		}
	}
	return IGUIElement::OnEvent(event);
}

}
