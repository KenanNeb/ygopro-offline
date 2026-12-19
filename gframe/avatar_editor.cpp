// The character editor: main menu > Character. A big preview on the left, one tab per part
// (outfit, hair, face, ...) and a grid of the options of the chosen tab, each drawn on the current look.
#include <ctime>
#include "game.h"
#include "data_manager.h"
#include "sound_manager.h"
#include "image_manager.h"

namespace ygo {

static const int kAvatarTabOrder[AVATAR_CATEGORY_COUNT] = {
	AVATAR_OUTFIT, AVATAR_HEAD, AVATAR_FACE, AVATAR_EYES, AVATAR_GLASSES, AVATAR_EXTRAS, AVATAR_DISK, AVATAR_SKIN,
};

void Game::InitAvatarEditor() {
	wAvatar = env->addWindow(irr::core::rect<irr::s32>(12, 12, 1012, 628), false, dataManager.GetSysString(AVATAR_STRING_TITLE));
	wAvatar->getCloseButton()->setVisible(false);
	wAvatar->setDraggable(false);
	wAvatar->setVisible(false);
	avatarPreview = new AvatarElement(env, wAvatar, -1, irr::core::recti(20, 40, 330, 600), &avatarArt, false);
	avatarPreview->drop();
	for(int i = 0; i < AVATAR_CATEGORY_COUNT; ++i) {
		int x = 345 + i * 80;
		btnAvatarTab[i] = env->addButton(irr::core::recti(x, 40, x + 78, 72), wAvatar, BUTTON_AVATAR_TAB + i,
		                                 dataManager.GetSysString(AVATAR_STRING_CATEGORY + kAvatarTabOrder[i]));
		btnAvatarTab[i]->setIsPushButton(true);
	}
	for(int i = 0; i < AVATAR_GRID_CELLS; ++i) {
		int col = i % 5, row = i / 5;
		int x = 345 + col * 129, y = 85 + row * 235;
		avatarCell[i] = new AvatarElement(env, wAvatar, BUTTON_AVATAR_ITEM + i, irr::core::recti(x, y, x + 121, y + 225), &avatarArt, true);
		avatarCell[i]->drop();
	}
	btnAvatarPrev = env->addButton(irr::core::recti(345, 555, 385, 590), wAvatar, BUTTON_AVATAR_PREV, L"<");
	stAvatarPage = env->addStaticText(L"", irr::core::recti(390, 562, 470, 585), false, false, wAvatar);
	stAvatarPage->setTextAlignment(irr::gui::EGUIA_CENTER, irr::gui::EGUIA_CENTER);
	btnAvatarNext = env->addButton(irr::core::recti(475, 555, 515, 590), wAvatar, BUTTON_AVATAR_NEXT, L">");
	btnAvatarRandom = env->addButton(irr::core::recti(605, 555, 725, 590), wAvatar, BUTTON_AVATAR_RANDOM, dataManager.GetSysString(AVATAR_STRING_RANDOM));
	btnAvatarSave = env->addButton(irr::core::recti(735, 555, 855, 590), wAvatar, BUTTON_AVATAR_SAVE, dataManager.GetSysString(AVATAR_STRING_SAVE));
	btnAvatarCancel = env->addButton(irr::core::recti(865, 555, 985, 590), wAvatar, BUTTON_AVATAR_CANCEL, dataManager.GetSysString(AVATAR_STRING_CANCEL));
}

void Game::ShowAvatarEditor() {
	if(!avatarArt.IsReady()) {
		env->addMessageBox(L"", dataManager.GetSysString(AVATAR_STRING_MISSING));
		return;
	}
	avatarEditing = gameConf.avatar;
	ClampAvatar(&avatarEditing, avatarArt.Counts());
	if(StoryRewardLocked(STORY_REWARD_DISK, avatarEditing.part[AVATAR_DISK]))
		avatarEditing.part[AVATAR_DISK] = 0;
	avatarTab = 0;
	avatarPage = 0;
	RefreshAvatarEditor();
	HideElement(wMainMenu);
	ShowElement(wAvatar);
}

void Game::RefreshAvatarEditor() {
	const AvatarCounts& counts = avatarArt.Counts();
	int category = kAvatarTabOrder[avatarTab];
	int count = counts.count[category];
	int pages = count > 0 ? (count + AVATAR_GRID_CELLS - 1) / AVATAR_GRID_CELLS : 1;
	if(avatarPage >= pages)
		avatarPage = pages - 1;
	if(avatarPage < 0)
		avatarPage = 0;
	avatarPreview->SetParts(avatarEditing);
	for(int i = 0; i < AVATAR_CATEGORY_COUNT; ++i)
		btnAvatarTab[i]->setPressed(i == avatarTab);
	for(int i = 0; i < AVATAR_GRID_CELLS; ++i) {
		int option = avatarPage * AVATAR_GRID_CELLS + i;
		AvatarElement* cell = avatarCell[i];
		cell->setVisible(option < count);
		if(option >= count)
			continue;
		AvatarParts look = avatarEditing;
		look.part[category] = (uint8_t)option;
		cell->SetParts(look);
		cell->SetCloseUp(AvatarCloseUp(category));
		cell->SetSelected(avatarEditing.part[category] == option);
		// a duel disk won in story mode is shown dark until its chapter is won
		int chapter = 0;
		bool locked = category == AVATAR_DISK && StoryRewardLocked(STORY_REWARD_DISK, option, &chapter);
		cell->SetLocked(locked);
		if(locked) {
			wchar_t hint[128];
			myswprintf(hint, dataManager.GetSysString(STORY_STRING_UNLOCK_HINT), chapter);
			cell->setToolTipText(hint);
		} else {
			cell->setToolTipText(L"");
		}
	}
	bool paged = pages > 1;
	btnAvatarPrev->setVisible(paged);
	btnAvatarNext->setVisible(paged);
	stAvatarPage->setVisible(paged);
	btnAvatarPrev->setEnabled(avatarPage > 0);
	btnAvatarNext->setEnabled(avatarPage + 1 < pages);
	wchar_t buf[32];
	myswprintf(buf, dataManager.GetSysString(AVATAR_STRING_COUNT), avatarPage + 1, pages);
	stAvatarPage->setText(buf);
}

void Game::CloseAvatarEditor(bool save) {
	if(save) {
		gameConf.avatar = avatarEditing;
		SaveConfig();
	}
	HideElement(wAvatar);
	ShowElement(wMainMenu);
}

bool Game::OnAvatarEditorEvent(const irr::SEvent& event) {
	if(event.EventType != irr::EET_GUI_EVENT || event.GUIEvent.EventType != irr::gui::EGET_BUTTON_CLICKED || !event.GUIEvent.Caller)
		return false;
	irr::s32 id = event.GUIEvent.Caller->getID();
	if(id == BUTTON_AVATAR) {
		soundManager.PlaySoundEffect(SOUND_MENU);
		ShowAvatarEditor();
		return true;
	}
	if(!wAvatar || !wAvatar->isVisible())
		return false;
	if(id >= BUTTON_AVATAR_TAB && id < BUTTON_AVATAR_TAB + AVATAR_CATEGORY_COUNT) {
		soundManager.PlaySoundEffect(SOUND_BUTTON);
		avatarTab = id - BUTTON_AVATAR_TAB;
		avatarPage = 0;
		RefreshAvatarEditor();
		return true;
	}
	if(id >= BUTTON_AVATAR_ITEM && id < BUTTON_AVATAR_ITEM + AVATAR_GRID_CELLS) {
		soundManager.PlaySoundEffect(SOUND_BUTTON);
		int category = kAvatarTabOrder[avatarTab];
		int option = avatarPage * AVATAR_GRID_CELLS + (id - BUTTON_AVATAR_ITEM);
		if(category == AVATAR_DISK && StoryRewardLocked(STORY_REWARD_DISK, option))
			return true;
		if(option < avatarArt.Counts().count[category]) {
			avatarEditing.part[category] = (uint8_t)option;
			RefreshAvatarEditor();
		}
		return true;
	}
	switch(id) {
	case BUTTON_AVATAR_PREV:
	case BUTTON_AVATAR_NEXT:
		soundManager.PlaySoundEffect(SOUND_BUTTON);
		avatarPage += id == BUTTON_AVATAR_NEXT ? 1 : -1;
		RefreshAvatarEditor();
		return true;
	case BUTTON_AVATAR_RANDOM:
		soundManager.PlaySoundEffect(SOUND_BUTTON);
		avatarEditing = RandomAvatar(avatarArt.Counts(), (uint32_t)std::time(nullptr) ^ device->getTimer()->getRealTime());
		if(StoryRewardLocked(STORY_REWARD_DISK, avatarEditing.part[AVATAR_DISK]))
			avatarEditing.part[AVATAR_DISK] = 0;
		RefreshAvatarEditor();
		return true;
	case BUTTON_AVATAR_SAVE:
	case BUTTON_AVATAR_CANCEL:
		soundManager.PlaySoundEffect(SOUND_MENU);
		CloseAvatarEditor(id == BUTTON_AVATAR_SAVE);
		return true;
	}
	return false;
}

// The duelists' own looks in the picture box of their profile frames (drawn after the frames).
void Game::DrawAvatarPortraits() {
	if(!avatarArt.IsReady())
		return;
	for(int side = 0; side < 2; ++side) {
		AvatarParts parts;
		if(!imageManager.GetBorder(border_shown[side], side == 1) || !UnpackAvatar(avatar_shown[side], &parts, &avatarArt.Counts()))
			continue;
		// the picture box of a frame (602 x 194 picture drawn 303 x 97): x 12..143 (mirrored 458..589), y 53..185
		int left = side == 0 ? 327 : 689;
		int box_x = side == 0 ? left + 7 : left + 231;
		irr::core::recti box = Resize(box_x, 34, box_x + 65, 98);
		avatarArt.Draw(driver, parts, box, true, nullptr, side == 1);
	}
}

}
