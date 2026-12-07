#include "character_view.h"
#include <algorithm>
#include <cstdio>
#include <string>
#include <vector>
#include "file_system.h"
#include "game.h"

namespace ygo {

static bool ReadText(const char* path, std::string* out) {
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

bool CharacterView::Load(irr::video::IVideoDriver* driver, int side, uint8_t character_id) {
	if(side < 0 || side > 1)
		return false;
	Unload(side);
	const char* folder = CharacterFolder(character_id);
	if(!folder || !driver)
		return false;
	char path[256];
	std::snprintf(path, sizeof path, "characters/%s/character.conf", folder);
	std::string text;
	CharacterInfo info;
	if(!ReadText(path, &text) || !ParseCharacterConf(text.c_str(), &info)) {
		char msg[300];
		std::snprintf(msg, sizeof msg, "Character \"%s\": missing or invalid %s", folder, path);
		mainGame->ErrorLog(msg);
		return false;
	}
	std::snprintf(path, sizeof path, "characters/%s/idle.png", folder);
	irr::video::ITexture* idle = driver->getTexture(path);
	std::snprintf(path, sizeof path, "characters/%s/attack.png", folder);
	irr::video::ITexture* attack = driver->getTexture(path);
	if(!idle || !attack) {
		char msg[300];
		std::snprintf(msg, sizeof msg, "Character \"%s\": cannot load idle.png / attack.png", folder);
		mainGame->ErrorLog(msg);
		return false;
	}
	sides_[side].id = character_id;
	sides_[side].info = info;
	sides_[side].idle = idle;
	sides_[side].attack = attack;
	loaded_[side] = true;
	return true;
}

void CharacterView::Request(int side, uint8_t character_id) {
	if(side < 0 || side > 1)
		return;
	requested_[side] = character_id;
	std::lock_guard<std::mutex> lock(pending_mutex_);
	pending_[side] = character_id;
	has_pending_[side] = true;
}

void CharacterView::Unload(int side) {
	if(side < 0 || side > 1)
		return;
	loaded_[side] = false;
	sides_[side] = Side();
}

void CharacterView::PlayAttack(int side, uint32_t now_ms) {
	if(!IsLoaded(side))
		return;
	std::lock_guard<std::mutex> lock(pending_mutex_);
	clock_.PlayAttack(side, now_ms);
}

void CharacterView::Draw(irr::video::IVideoDriver* driver, uint32_t now_ms, const irr::core::recti& you, const irr::core::recti& opp) {
	// load what other threads asked for: textures must be created on the render thread
	for(int side = 0; side < 2; ++side) {
		uint8_t id = 0;
		bool load = false;
		{
			std::lock_guard<std::mutex> lock(pending_mutex_);
			if(has_pending_[side]) {
				id = pending_[side];
				load = true;
				has_pending_[side] = false;
			}
		}
		if(load) {
			if(id)
				Load(driver, side, id);
			else
				Unload(side);
		}
	}
	DrawSide(driver, 0, now_ms, you, false);
	// the opponent stands on the other side of the field and faces the other way
	DrawSide(driver, 1, now_ms, opp, true);
}

void CharacterView::DrawSide(irr::video::IVideoDriver* driver, int side, uint32_t now_ms, const irr::core::recti& area, bool mirror) {
	if(!IsLoaded(side))
		return;
	const Side& s = sides_[side];
	const CharacterInfo& info = s.info;
	CharacterClock::FrameRef ref;
	{
		std::lock_guard<std::mutex> lock(pending_mutex_);
		ref = clock_.Frame(side, now_ms, info.idle_frames, info.attack_frames, info.fps);
	}
	irr::video::ITexture* tex = ref.attack ? s.attack : s.idle;
	FramePos p = FrameRect(info, ref.index);
	// keep the frame's aspect ratio, fit it into the area, feet at the bottom, centred horizontally
	float scale = std::min((float)area.getWidth() / info.frame_w, (float)area.getHeight() / info.frame_h);
	int w = (int)(info.frame_w * scale), h = (int)(info.frame_h * scale);
	int x = area.UpperLeftCorner.X + (area.getWidth() - w) / 2;
	int y = area.LowerRightCorner.Y - h;
	irr::core::recti dest(x, y, x + w, y + h);
	irr::core::recti src(p.x, p.y, p.x + info.frame_w, p.y + info.frame_h);
	if(mirror)
		src = irr::core::recti(p.x + info.frame_w, p.y, p.x, p.y + info.frame_h);  // reversed X = horizontal flip
	driver->draw2DImage(tex, dest, src, nullptr, nullptr, true);
}

}
