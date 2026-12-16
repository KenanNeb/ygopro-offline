#ifndef COMPANION_VIEW_H
#define COMPANION_VIEW_H

#include <irrlicht.h>
#include <mutex>
#include "companion_data.h"

namespace ygo {

constexpr int COMPANION_SLOT_ME = 0;
constexpr int COMPANION_SLOT_OPPONENT = 1;
constexpr int COMPANION_SLOT_PREVIEW = 2;   // the big one in the Companion window
constexpr int COMPANION_SLOTS = 3;

// The companion monsters: the picture of a card cut into an arch, standing on a stand
// (textures/companion/, drawn by tools/companion/make_companion_art.py). With no card picture
// a glowing orb stands there instead.
class CompanionView {
public:
	// Any thread: what a slot shows (code 0 = nothing); the picture is made at the next Draw.
	void Request(int slot, uint32_t code, int style);
	// Any thread: a little jump when that duelist attacks.
	void PlayAttack(int slot, uint32_t now_ms);
	// Render thread only. Draws one slot into `area` (feet at the bottom). Missing pictures are skipped.
	void Draw(irr::video::IVideoDriver* driver, int slot, uint32_t now_ms, const irr::core::recti& area,
	          const irr::core::recti* clip = nullptr);
	// Render thread only: true once the slot's card picture was found (false: the orb is shown).
	bool HasPicture(int slot) const { return slot >= 0 && slot < COMPANION_SLOTS && slots_[slot].art; }

private:
	struct Slot {
		uint32_t code{};
		int style{};
		irr::video::ITexture* art{};
		uint32_t attack_ms{};
		bool attacking{};
	};
	Slot slots_[COMPANION_SLOTS];
	std::mutex mutex_;
	uint32_t pending_code_[COMPANION_SLOTS]{};
	int pending_style_[COMPANION_SLOTS]{};
	bool has_pending_[COMPANION_SLOTS]{};
	uint32_t pending_attack_[COMPANION_SLOTS]{};
	bool has_attack_[COMPANION_SLOTS]{};
	bool loaded_{};
	irr::video::ITexture* pedestal_[COMPANION_STYLE_COUNT]{};
	irr::video::ITexture* frame_{};
	irr::video::ITexture* beam_{};
	irr::video::ITexture* glow_{};
	irr::video::ITexture* orb_{};
	irr::video::ITexture* spark_{};
	void LoadArt(irr::video::IVideoDriver* driver);
	irr::video::ITexture* MakePicture(irr::video::IVideoDriver* driver, int slot, uint32_t code);
	void Apply(irr::video::IVideoDriver* driver, int slot);
};

// A GUI element showing the preview slot (the Companion window).
class CompanionElement : public irr::gui::IGUIElement {
public:
	CompanionElement(irr::gui::IGUIEnvironment* env, irr::gui::IGUIElement* parent, irr::s32 id,
	                 const irr::core::recti& rect, CompanionView* view, irr::IrrlichtDevice* device);
	void draw() override;

private:
	CompanionView* view_;
	irr::IrrlichtDevice* device_;
};

}

#endif
