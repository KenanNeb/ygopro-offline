#include "image_skin.h"
#include <cwchar>

namespace ygo {

static const wchar_t* const COLOR_NAMES[irr::gui::EGDC_COUNT] = {
	L"EGDC_3D_DARK_SHADOW", L"EGDC_3D_SHADOW", L"EGDC_3D_FACE", L"EGDC_3D_HIGH_LIGHT", L"EGDC_3D_LIGHT",
	L"EGDC_ACTIVE_BORDER", L"EGDC_ACTIVE_CAPTION", L"EGDC_APP_WORKSPACE", L"EGDC_BUTTON_TEXT", L"EGDC_GRAY_TEXT",
	L"EGDC_HIGH_LIGHT", L"EGDC_HIGH_LIGHT_TEXT", L"EGDC_INACTIVE_BORDER", L"EGDC_INACTIVE_CAPTION", L"EGDC_TOOLTIP",
	L"EGDC_TOOLTIP_BACKGROUND", L"EGDC_SCROLLBAR", L"EGDC_WINDOW", L"EGDC_WINDOW_SYMBOL", L"EGDC_ICON",
	L"EGDC_ICON_HIGH_LIGHT", L"EGDC_GRAY_WINDOW_SYMBOL", L"EGDC_EDITABLE", L"EGDC_GRAY_EDITABLE", L"EGDC_FOCUSED_EDITABLE",
};

static const wchar_t* const PART_NAMES[ImageGUISkin::PART_COUNT] = {
	L"Button", L"Pressed", L"ButtonDisabled",
	L"MenuBar", L"MenuPane", L"MenuPressed",
	L"EditBox", L"EditBoxDisabled", L"CheckBox", L"CheckBoxDisabled", L"ComboBox", L"ComboBoxDisabled",
	L"SunkenPane", L"TabControl", L"TabButton", L"TabButtonPressed", L"Window",
};

static int PartByName(const wchar_t* name) {
	for(int i = 0; i < ImageGUISkin::PART_COUNT; ++i)
		if(!std::wcscmp(name, PART_NAMES[i]))
			return i;
	return -1;
}

static int IntAttr(irr::io::IXMLReader* xml, const wchar_t* name, int def) {
	const wchar_t* v = xml->getAttributeValue(name);
	return v ? (int)std::wcstol(v, nullptr, 10) : def;
}

static irr::video::SColor ColorAttr(irr::io::IXMLReader* xml) {
	return irr::video::SColor(IntAttr(xml, L"a", 255), IntAttr(xml, L"r", 255), IntAttr(xml, L"g", 255), IntAttr(xml, L"b", 255));
}

static std::string Narrow(const wchar_t* s) {
	std::string out;
	for(; *s; ++s)
		out += (*s < 128) ? (char)*s : '_';
	return out;
}

ImageGUISkin::ImageGUISkin(irr::video::IVideoDriver* driver, irr::gui::IGUISkin* fallback)
	: driver(driver), fallback(fallback) {
	fallback->grab();
	for(int i = 0; i < irr::gui::EGDC_COUNT; ++i)
		colors[i] = fallback->getColor((irr::gui::EGUI_DEFAULT_COLOR)i);
}

ImageGUISkin::~ImageGUISkin() {
	fallback->drop();
}

std::wstring ImageGUISkin::ReadName(irr::io::IFileSystem* fs, const std::string& dir) {
	std::wstring name;
	irr::io::IXMLReader* xml = fs->createXMLReader((dir + "/skin.xml").c_str());
	if(!xml)
		return name;
	while(xml->read()) {
		if(xml->getNodeType() == irr::io::EXN_ELEMENT && !std::wcscmp(xml->getNodeName(), L"Name")) {
			const wchar_t* v = xml->getAttributeValue(L"data");
			if(v)
				name = v;
			break;
		}
	}
	xml->drop();
	return name;
}

bool ImageGUISkin::Load(irr::io::IFileSystem* fs, const std::string& dir) {
	irr::io::IXMLReader* xml = fs->createXMLReader((dir + "/skin.xml").c_str());
	if(!xml)
		return false;
	int stack[16];
	int depth = 0;
	int current = -1;
	bool in_global = false;
	bool any_texture = false;
	while(xml->read()) {
		if(xml->getNodeType() == irr::io::EXN_ELEMENT) {
			const wchar_t* name = xml->getNodeName();
			int id = PartByName(name);
			if(id >= 0) {
				const wchar_t* tex = xml->getAttributeValue(L"texture");
				if(tex) {
					parts[id].texture = driver->getTexture((dir + "/" + Narrow(tex)).c_str());
					any_texture |= parts[id].texture != nullptr;
				}
				current = id;
				if(!xml->isEmptyElement() && depth < 16)
					stack[depth++] = id;
			} else if(!std::wcscmp(name, L"SrcBorder") || !std::wcscmp(name, L"DstBorder")) {
				if(current >= 0) {
					irr::core::recti r(IntAttr(xml, L"tlx", 0), IntAttr(xml, L"tly", 0), IntAttr(xml, L"brx", 0), IntAttr(xml, L"bry", 0));
					(name[0] == L'S' ? parts[current].src_border : parts[current].dst_border) = r;
				}
			} else if(!std::wcscmp(name, L"Color")) {
				if(current >= 0)
					parts[current].color = ColorAttr(xml);
			} else if(!std::wcscmp(name, L"Global")) {
				in_global = !xml->isEmptyElement();
			} else if(in_global) {
				for(int i = 0; i < irr::gui::EGDC_COUNT; ++i)
					if(!std::wcscmp(name, COLOR_NAMES[i]))
						colors[i] = ColorAttr(xml);
			}
		} else if(xml->getNodeType() == irr::io::EXN_ELEMENT_END) {
			const wchar_t* name = xml->getNodeName();
			if(PartByName(name) >= 0) {
				if(depth > 0)
					--depth;
				current = depth > 0 ? stack[depth - 1] : -1;
			} else if(!std::wcscmp(name, L"Global")) {
				in_global = false;
			}
		}
	}
	xml->drop();
	// a pressed or disabled look the skin does not have falls back to the normal one
	const int pairs[][2] = { { BUTTON_PRESSED, BUTTON }, { BUTTON_DISABLED, BUTTON }, { MENU_PRESSED, MENU_PANE },
	                         { EDIT_BOX_DISABLED, EDIT_BOX }, { CHECK_BOX_DISABLED, CHECK_BOX }, { COMBO_BOX_DISABLED, COMBO_BOX },
	                         { TAB_BUTTON_PRESSED, TAB_BUTTON } };
	for(auto& p : pairs)
		if(!parts[p[0]].texture)
			parts[p[0]] = parts[p[1]];
	if(parts[WINDOW].texture && parts[WINDOW].texture->getColorFormat() == irr::video::ECF_A8R8G8B8) {
		auto* tex = parts[WINDOW].texture;
		const irr::u32* px = static_cast<const irr::u32*>(tex->lock(irr::video::ETLM_READ_ONLY));
		if(px) {
			auto size = tex->getSize();
			irr::u32 pitch = tex->getPitch() / 4;
			unsigned long long r = 0, g = 0, b = 0, n = 0;
			for(irr::u32 y = 0; y < size.Height; y += 4)
				for(irr::u32 x = 0; x < size.Width; x += 4) {
					irr::video::SColor c(px[y * pitch + x]);
					r += c.getRed(); g += c.getGreen(); b += c.getBlue(); ++n;
				}
			tex->unlock();
			if(n)
				panel_color = irr::video::SColor(230, (irr::u32)(r / n), (irr::u32)(g / n), (irr::u32)(b / n));
		}
	}
	return any_texture;
}

irr::video::SColor ImageGUISkin::getColor(irr::gui::EGUI_DEFAULT_COLOR color) const {
	if(color < 0 || color >= irr::gui::EGDC_COUNT)
		return irr::video::SColor();
	return colors[color];
}

void ImageGUISkin::setColor(irr::gui::EGUI_DEFAULT_COLOR which, irr::video::SColor newColor) {
	if(which >= 0 && which < irr::gui::EGDC_COUNT)
		colors[which] = newColor;
}

// 9-slice: corners keep their size, edges stretch one way, the middle both ways
bool ImageGUISkin::DrawPart(PartId id, const irr::core::recti& rect, const irr::core::recti* clip) {
	const Part& p = parts[id];
	if(!p.texture)
		return false;
	auto size = p.texture->getOriginalSize();
	irr::s32 tw = size.Width, th = size.Height;
	irr::s32 rw = rect.getWidth(), rh = rect.getHeight();
	if(rw <= 0 || rh <= 0)
		return true;
	// a border wider than half the picture or the target (skins use 255 for "stretch all") is cut down
	auto clampx = [](irr::s32 v, irr::s32 limit) { return v < 0 ? 0 : (v > limit / 2 ? limit / 2 : v); };
	irr::s32 sl = clampx(p.src_border.UpperLeftCorner.X, tw), sr = clampx(p.src_border.LowerRightCorner.X, tw);
	irr::s32 st = clampx(p.src_border.UpperLeftCorner.Y, th), sb = clampx(p.src_border.LowerRightCorner.Y, th);
	irr::s32 dl = clampx(p.dst_border.UpperLeftCorner.X, rw), dr = clampx(p.dst_border.LowerRightCorner.X, rw);
	irr::s32 dt = clampx(p.dst_border.UpperLeftCorner.Y, rh), db = clampx(p.dst_border.LowerRightCorner.Y, rh);
	if(sl == tw / 2 && sr == tw / 2) { sl = sr = 0; dl = dr = 0; }
	if(st == th / 2 && sb == th / 2) { st = sb = 0; dt = db = 0; }
	irr::s32 sx[4] = { 0, sl, tw - sr, tw };
	irr::s32 sy[4] = { 0, st, th - sb, th };
	irr::s32 dx[4] = { rect.UpperLeftCorner.X, rect.UpperLeftCorner.X + dl, rect.LowerRightCorner.X - dr, rect.LowerRightCorner.X };
	irr::s32 dy[4] = { rect.UpperLeftCorner.Y, rect.UpperLeftCorner.Y + dt, rect.LowerRightCorner.Y - db, rect.LowerRightCorner.Y };
	irr::video::SColor c[4] = { p.color, p.color, p.color, p.color };
	for(int y = 0; y < 3; ++y) {
		for(int x = 0; x < 3; ++x) {
			irr::core::recti src(sx[x], sy[y], sx[x + 1], sy[y + 1]);
			irr::core::recti dst(dx[x], dy[y], dx[x + 1], dy[y + 1]);
			if(src.getWidth() <= 0 || src.getHeight() <= 0 || dst.getWidth() <= 0 || dst.getHeight() <= 0)
				continue;
			driver->draw2DImage(p.texture, dst, src, clip, c, true);
		}
	}
	return true;
}

void ImageGUISkin::draw3DButtonPaneStandard(irr::gui::IGUIElement* element, const irr::core::recti& rect, const irr::core::recti* clip) {
	PartId id = (element && !element->isEnabled()) ? BUTTON_DISABLED : BUTTON;
	if(!DrawPart(id, rect, clip))
		fallback->draw3DButtonPaneStandard(element, rect, clip);
}

void ImageGUISkin::draw3DButtonPanePressed(irr::gui::IGUIElement* element, const irr::core::recti& rect, const irr::core::recti* clip) {
	if(!DrawPart(BUTTON_PRESSED, rect, clip))
		fallback->draw3DButtonPanePressed(element, rect, clip);
}

void ImageGUISkin::draw3DSunkenPane(irr::gui::IGUIElement* element, irr::video::SColor bgcolor, bool flat, bool fillBackGround,
                                    const irr::core::recti& rect, const irr::core::recti* clip) {
	if(fillBackGround) {
		PartId id = SUNKEN_PANE;
		bool enabled = !element || element->isEnabled();
		if(element) {
			switch(element->getType()) {
			case irr::gui::EGUIET_EDIT_BOX: id = enabled ? EDIT_BOX : EDIT_BOX_DISABLED; break;
			case irr::gui::EGUIET_CHECK_BOX: id = enabled ? CHECK_BOX : CHECK_BOX_DISABLED; break;
			case irr::gui::EGUIET_COMBO_BOX: id = enabled ? COMBO_BOX : COMBO_BOX_DISABLED; break;
			default: break;
			}
		}
		if(DrawPart(id, rect, clip))
			return;
	}
	fallback->draw3DSunkenPane(element, bgcolor, flat, fillBackGround, rect, clip);
}

irr::core::recti ImageGUISkin::draw3DWindowBackground(irr::gui::IGUIElement* element, bool drawTitleBar, irr::video::SColor titleBarColor,
                                                      const irr::core::recti& rect, const irr::core::recti* clip,
                                                      irr::core::recti* checkClientArea) {
	if(checkClientArea || !parts[WINDOW].texture)
		return fallback->draw3DWindowBackground(element, drawTitleBar, titleBarColor, rect, clip, checkClientArea);
	DrawPart(WINDOW, rect, clip);
	irr::core::recti client;
	irr::core::recti title = fallback->draw3DWindowBackground(element, drawTitleBar, titleBarColor, rect, clip, &client);
	if(drawTitleBar) {
		irr::core::recti bar(rect.UpperLeftCorner.X + 2, rect.UpperLeftCorner.Y + 2, rect.LowerRightCorner.X - 2, title.LowerRightCorner.Y + 2);
		irr::video::SColor left = titleBarColor, right = titleBarColor;
		left.setAlpha(200);
		right.setAlpha(60);
		driver->draw2DRectangle(bar, left, right, left, right, clip);
	}
	return title;
}

void ImageGUISkin::draw3DMenuPane(irr::gui::IGUIElement* element, const irr::core::recti& rect, const irr::core::recti* clip) {
	if(!DrawPart(MENU_PANE, rect, clip))
		fallback->draw3DMenuPane(element, rect, clip);
}

void ImageGUISkin::draw3DToolBar(irr::gui::IGUIElement* element, const irr::core::recti& rect, const irr::core::recti* clip) {
	if(!DrawPart(MENU_BAR, rect, clip))
		fallback->draw3DToolBar(element, rect, clip);
}

void ImageGUISkin::draw3DTabButton(irr::gui::IGUIElement* element, bool active, const irr::core::recti& rect,
                                   const irr::core::recti* clip, irr::gui::EGUI_ALIGNMENT alignment) {
	if(!DrawPart(active ? TAB_BUTTON_PRESSED : TAB_BUTTON, rect, clip))
		fallback->draw3DTabButton(element, active, rect, clip, alignment);
}

void ImageGUISkin::draw3DTabBody(irr::gui::IGUIElement* element, bool border, bool background, const irr::core::recti& rect,
                                 const irr::core::recti* clip, irr::s32 tabHeight, irr::gui::EGUI_ALIGNMENT alignment) {
	if(background && parts[TAB_CONTROL].texture) {
		irr::s32 h = tabHeight >= 0 ? tabHeight : getSize(irr::gui::EGDS_BUTTON_HEIGHT);
		irr::core::recti body = rect;
		if(alignment == irr::gui::EGUIA_UPPERLEFT)
			body.UpperLeftCorner.Y += h - 1;
		else
			body.LowerRightCorner.Y -= h - 1;
		DrawPart(TAB_CONTROL, body, clip);
		return;
	}
	fallback->draw3DTabBody(element, border, background, rect, clip, tabHeight, alignment);
}

}
