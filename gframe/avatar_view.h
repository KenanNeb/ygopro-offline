#ifndef AVATAR_VIEW_H
#define AVATAR_VIEW_H

#include <irrlicht.h>
#include <map>
#include "avatar.h"

namespace ygo {

// Pictures of the character editor (textures/avatar/) and drawing a look from them.
// Render thread only (creates textures).
class AvatarArt {
public:
	// Reads textures/avatar/parts.conf. False (and nothing is drawn) when it is missing or broken.
	bool Load(irr::video::IVideoDriver* driver);
	bool IsReady() const { return ready_; }
	const AvatarCounts& Counts() const { return counts_; }
	// Draws the layers into `dest`, keeping the canvas aspect: the whole body (feet at the bottom)
	// or the head close up. `mirror` faces the other way.
	void Draw(irr::video::IVideoDriver* driver, const AvatarParts& parts, const irr::core::recti& dest, bool closeup,
	          const irr::core::recti* clip, bool mirror = false, irr::video::SColor color = irr::video::SColor(255, 255, 255, 255));
	irr::video::ITexture* Check() const { return check_; }

private:
	irr::video::ITexture* Layer(int category, int option, bool back);
	irr::video::IVideoDriver* driver_{};
	AvatarCounts counts_;
	bool ready_{};
	std::map<int, irr::video::ITexture*> cache_;  // nullptr: no such picture
	irr::video::ITexture* check_{};
};

// A GUI element showing a look: the big preview, or one clickable cell of the item grid
// (a click is sent to the parent as EGET_BUTTON_CLICKED with this element's id).
class AvatarElement : public irr::gui::IGUIElement {
public:
	AvatarElement(irr::gui::IGUIEnvironment* env, irr::gui::IGUIElement* parent, irr::s32 id,
	              const irr::core::recti& rect, AvatarArt* art, bool clickable);
	void SetParts(const AvatarParts& parts) { parts_ = parts; }
	const AvatarParts& Parts() const { return parts_; }
	void SetCloseUp(bool closeup) { closeup_ = closeup; }
	void SetSelected(bool selected) { selected_ = selected; }
	// a dark cell: the option is won in story mode and not won yet
	void SetLocked(bool locked) { locked_ = locked; }
	void draw() override;
	bool OnEvent(const irr::SEvent& event) override;

private:
	AvatarArt* art_;
	AvatarParts parts_;
	bool clickable_;
	bool closeup_{};
	bool selected_{};
	bool locked_{};
};

}

#endif
