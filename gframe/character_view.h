#ifndef CHARACTER_VIEW_H
#define CHARACTER_VIEW_H

#include <irrlicht.h>
#include <atomic>
#include <mutex>
#include "character_anim.h"

namespace ygo {

// The duelists' characters standing beside the field (side 0 = you, 1 = opponent).
// Frames are pre-rendered sprite sheets in characters/<folder>/; a missing or broken
// character is simply not drawn.
class CharacterView {
public:
	// Any thread: ask for a character (0 = none); it is loaded at the next Draw on the render thread.
	void Request(int side, uint8_t character_id);
	// Render thread only (creates textures).
	bool Load(irr::video::IVideoDriver* driver, int side, uint8_t character_id);
	void Unload(int side);
	void PlayAttack(int side, uint32_t now_ms);
	// `you` and `opp` are the screen rectangles the characters stand in (feet at the bottom).
	void Draw(irr::video::IVideoDriver* driver, uint32_t now_ms, const irr::core::recti& you, const irr::core::recti& opp);
	bool IsLoaded(int side) const { return side >= 0 && side < 2 && loaded_[side]; }
	// Any thread: the character last requested for a side (0 = none).
	uint8_t CharacterAt(int side) const { return (side >= 0 && side < 2) ? requested_[side].load() : 0; }

private:
	struct Side {
		uint8_t id{};
		CharacterInfo info;
		irr::video::ITexture* idle{};
		irr::video::ITexture* attack{};
	};
	Side sides_[2];
	CharacterClock clock_;           // guarded by pending_mutex_ (attacks come from the duel thread)
	std::atomic<bool> loaded_[2]{};
	std::atomic<uint8_t> requested_[2]{};  // set on the render thread, read by PlayAttack on the duel thread
	std::mutex pending_mutex_;
	uint8_t pending_[2]{};
	bool has_pending_[2]{};
	void DrawSide(irr::video::IVideoDriver* driver, int side, uint32_t now_ms, const irr::core::recti& area, bool mirror);
};

}

#endif
