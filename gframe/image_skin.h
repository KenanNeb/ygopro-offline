#ifndef YGO_IMAGE_SKIN_H
#define YGO_IMAGE_SKIN_H

// GUI skin made of pictures: skins/<n>/skin.xml (the format TDOANE uses).
// Every part (button, window, tab, ...) is a texture drawn as a 9-slice: the borders keep their size,
// the middle stretches. Colours in <Global> replace the default GUI colours.
// Everything the XML does not describe is drawn by the normal Irrlicht skin.

#include <irrlicht.h>
#include <string>

namespace ygo {

class ImageGUISkin : public irr::gui::IGUISkin {
public:
	struct Part {
		irr::video::ITexture* texture{};
		irr::core::recti src_border{};  // left, top, right, bottom widths in the texture
		irr::core::recti dst_border{};  // the same widths on screen
		irr::video::SColor color{ 0xffffffff };
	};
	enum PartId {
		BUTTON, BUTTON_PRESSED, BUTTON_DISABLED,
		MENU_BAR, MENU_PANE, MENU_PRESSED,
		EDIT_BOX, EDIT_BOX_DISABLED, CHECK_BOX, CHECK_BOX_DISABLED, COMBO_BOX, COMBO_BOX_DISABLED,
		SUNKEN_PANE, TAB_CONTROL, TAB_BUTTON, TAB_BUTTON_PRESSED, WINDOW,
		PART_COUNT
	};

	ImageGUISkin(irr::video::IVideoDriver* driver, irr::gui::IGUISkin* fallback);
	~ImageGUISkin() override;
	// reads <dir>/skin.xml; false if it is missing or has no picture
	bool Load(irr::io::IFileSystem* fs, const std::string& dir);
	// the <Name> in a skin.xml, or an empty string
	static std::wstring ReadName(irr::io::IFileSystem* fs, const std::string& dir);

	irr::video::SColor getColor(irr::gui::EGUI_DEFAULT_COLOR color) const override;
	void setColor(irr::gui::EGUI_DEFAULT_COLOR which, irr::video::SColor newColor) override;
	irr::s32 getSize(irr::gui::EGUI_DEFAULT_SIZE size) const override { return fallback->getSize(size); }
	const wchar_t* getDefaultText(irr::gui::EGUI_DEFAULT_TEXT text) const override { return fallback->getDefaultText(text); }
	void setDefaultText(irr::gui::EGUI_DEFAULT_TEXT which, const wchar_t* newText) override { fallback->setDefaultText(which, newText); }
	void setSize(irr::gui::EGUI_DEFAULT_SIZE which, irr::s32 size) override { fallback->setSize(which, size); }
	irr::gui::IGUIFont* getFont(irr::gui::EGUI_DEFAULT_FONT which = irr::gui::EGDF_DEFAULT) const override { return fallback->getFont(which); }
	void setFont(irr::gui::IGUIFont* font, irr::gui::EGUI_DEFAULT_FONT which = irr::gui::EGDF_DEFAULT) override { fallback->setFont(font, which); }
	irr::gui::IGUISpriteBank* getSpriteBank() const override { return fallback->getSpriteBank(); }
	void setSpriteBank(irr::gui::IGUISpriteBank* bank) override { fallback->setSpriteBank(bank); }
	irr::u32 getIcon(irr::gui::EGUI_DEFAULT_ICON icon) const override { return fallback->getIcon(icon); }
	void setIcon(irr::gui::EGUI_DEFAULT_ICON icon, irr::u32 index) override { fallback->setIcon(icon, index); }

	void draw3DButtonPaneStandard(irr::gui::IGUIElement* element, const irr::core::recti& rect, const irr::core::recti* clip = 0) override;
	void draw3DButtonPanePressed(irr::gui::IGUIElement* element, const irr::core::recti& rect, const irr::core::recti* clip = 0) override;
	void draw3DSunkenPane(irr::gui::IGUIElement* element, irr::video::SColor bgcolor, bool flat, bool fillBackGround,
	                      const irr::core::recti& rect, const irr::core::recti* clip = 0) override;
	irr::core::recti draw3DWindowBackground(irr::gui::IGUIElement* element, bool drawTitleBar, irr::video::SColor titleBarColor,
	                                        const irr::core::recti& rect, const irr::core::recti* clip = 0,
	                                        irr::core::recti* checkClientArea = 0) override;
	void draw3DMenuPane(irr::gui::IGUIElement* element, const irr::core::recti& rect, const irr::core::recti* clip = 0) override;
	void draw3DToolBar(irr::gui::IGUIElement* element, const irr::core::recti& rect, const irr::core::recti* clip = 0) override;
	void draw3DTabButton(irr::gui::IGUIElement* element, bool active, const irr::core::recti& rect,
	                     const irr::core::recti* clip = 0, irr::gui::EGUI_ALIGNMENT alignment = irr::gui::EGUIA_UPPERLEFT) override;
	void draw3DTabBody(irr::gui::IGUIElement* element, bool border, bool background, const irr::core::recti& rect,
	                   const irr::core::recti* clip = 0, irr::s32 tabHeight = -1,
	                   irr::gui::EGUI_ALIGNMENT alignment = irr::gui::EGUIA_UPPERLEFT) override;
	void drawIcon(irr::gui::IGUIElement* element, irr::gui::EGUI_DEFAULT_ICON icon, const irr::core::position2di position,
	              irr::u32 starttime = 0, irr::u32 currenttime = 0, bool loop = false, const irr::core::recti* clip = 0) override {
		// the fallback would tint the icon with its own (dark) symbol colour
		irr::gui::IGUISpriteBank* bank = fallback->getSpriteBank();
		if(!bank)
			return;
		bool enabled = element ? element->isEnabled() : true;
		bank->draw2DSprite(fallback->getIcon(icon), position, clip,
		                   getColor(enabled ? irr::gui::EGDC_WINDOW_SYMBOL : irr::gui::EGDC_GRAY_WINDOW_SYMBOL),
		                   starttime, currenttime, loop, true);
	}
	void draw2DRectangle(irr::gui::IGUIElement* element, const irr::video::SColor& color, const irr::core::recti& pos,
	                     const irr::core::recti* clip = 0) override {
		fallback->draw2DRectangle(element, color, pos, clip);
	}
	// average colour of the window picture: for panels that fill their background with one colour
	irr::video::SColor PanelColor() const { return panel_color; }

private:
	bool DrawPart(PartId id, const irr::core::recti& rect, const irr::core::recti* clip);

	irr::video::IVideoDriver* driver;
	irr::gui::IGUISkin* fallback;
	irr::video::SColor colors[irr::gui::EGDC_COUNT];
	Part parts[PART_COUNT];
	irr::video::SColor panel_color{ 230, 16, 24, 48 };
};

}

#endif
