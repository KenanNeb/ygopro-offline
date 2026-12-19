// The Companion window (main menu > Companion): pick the monster that stands beside the field in duels,
// its stand, and whether companions are shown at all. Also draws the two companions during a duel.
#include <algorithm>
#include <cwctype>
#include "game.h"
#include "data_manager.h"
#include "sound_manager.h"
#include "image_manager.h"
#include "../ocgcore/common.h"

namespace ygo {

static const size_t kMaxResults = 300;

void Game::InitCompanionEditor() {
	wCompanion = env->addWindow(irr::core::rect<irr::s32>(192, 70, 832, 570), false, dataManager.GetSysString(COMPANION_STRING_TITLE));
	wCompanion->getCloseButton()->setVisible(false);
	wCompanion->setDraggable(false);
	wCompanion->setVisible(false);
	auto* preview = new CompanionElement(env, wCompanion, -1, irr::core::recti(15, 30, 255, 330), &companionView, device);
	preview->drop();
	stCompanionName = env->addStaticText(L"", irr::core::recti(15, 334, 255, 372), false, true, wCompanion);
	stCompanionName->setTextAlignment(irr::gui::EGUIA_CENTER, irr::gui::EGUIA_UPPERLEFT);
	env->addStaticText(dataManager.GetSysString(COMPANION_STRING_STYLE), irr::core::recti(15, 378, 255, 396), false, false, wCompanion);
	// three stands on the first row, the two won in story mode on the second
	for(int i = 0; i < COMPANION_STYLE_COUNT; ++i) {
		int x = 15 + (i % 3) * 81, y = 398 + (i / 3) * 30;
		btnCompanionStyle[i] = env->addButton(irr::core::recti(x, y, x + 78, y + 26), wCompanion, BUTTON_COMPANION_STYLE + i,
		                                      dataManager.GetSysString(CompanionStyleString(i)));
		btnCompanionStyle[i]->setIsPushButton(true);
	}
	ebCompanionSearch = env->addEditBox(L"", irr::core::recti(270, 30, 520, 55), true, wCompanion, EDITBOX_COMPANION_SEARCH);
	ebCompanionSearch->setTextAlignment(irr::gui::EGUIA_UPPERLEFT, irr::gui::EGUIA_CENTER);
	env->addButton(irr::core::recti(525, 30, 625, 55), wCompanion, BUTTON_COMPANION_SEARCH, dataManager.GetSysString(COMPANION_STRING_SEARCH));
	stCompanionFound = env->addStaticText(L"", irr::core::recti(270, 60, 625, 80), false, false, wCompanion);
	lstCompanion = env->addListBox(irr::core::recti(270, 84, 625, 384), wCompanion, LISTBOX_COMPANION, true);
	lstCompanion->setItemHeight(22);
	env->addButton(irr::core::recti(270, 392, 450, 420), wCompanion, BUTTON_COMPANION_NONE, dataManager.GetSysString(COMPANION_STRING_NONE));
	chkCompanionShow = env->addCheckBox(true, irr::core::recti(15, 464, 390, 488), wCompanion, CHECKBOX_COMPANION_SHOW, dataManager.GetSysString(COMPANION_STRING_SHOW));
	env->addButton(irr::core::recti(400, 460, 508, 490), wCompanion, BUTTON_COMPANION_SAVE, dataManager.GetSysString(AVATAR_STRING_SAVE));
	env->addButton(irr::core::recti(517, 460, 625, 490), wCompanion, BUTTON_COMPANION_CANCEL, dataManager.GetSysString(AVATAR_STRING_CANCEL));
}

void Game::ShowCompanionEditor() {
	companionEditing = gameConf.companion;
	companionStyleEditing = ClampCompanionStyle(gameConf.companion_style);
	if(StoryRewardLocked(STORY_REWARD_STAND, companionStyleEditing))
		companionStyleEditing = 0;
	chkCompanionShow->setChecked(gameConf.show_companions);
	ebCompanionSearch->setText(L"");
	companionResults.clear();
	lstCompanion->clear();
	stCompanionFound->setText(dataManager.GetSysString(COMPANION_STRING_HINT));
	RefreshCompanionEditor();
	HideElement(wMainMenu);
	ShowElement(wCompanion);
	env->setFocus(ebCompanionSearch);
}

// Monsters whose name contains every word typed (any case), sorted by name.
void Game::SearchCompanions() {
	std::wstring query = ebCompanionSearch->getText();
	std::vector<std::wstring> words;
	std::wstring word;
	for(wchar_t c : query + L" ") {
		if(std::iswspace(c)) {
			if(!word.empty())
				words.push_back(word);
			word.clear();
		} else {
			word.push_back((wchar_t)std::towlower(c));
		}
	}
	companionResults.clear();
	lstCompanion->clear();
	if(words.empty()) {
		stCompanionFound->setText(dataManager.GetSysString(COMPANION_STRING_HINT));
		return;
	}
	std::vector<std::pair<std::wstring, uint32_t>> found;
	for(const auto& entry : dataManager.GetDataTable()) {
		const CardDataC& data = entry.second;
		if(!(data.type & TYPE_MONSTER) || (data.type & TYPE_TOKEN) || data.alias)
			continue;
		const wchar_t* name = dataManager.GetName(entry.first);
		if(!name || !name[0])
			continue;
		std::wstring lower = name;
		for(auto& c : lower)
			c = (wchar_t)std::towlower(c);
		bool all = true;
		for(const auto& w : words)
			if(lower.find(w) == std::wstring::npos) {
				all = false;
				break;
			}
		if(all)
			found.emplace_back(name, entry.first);
	}
	std::sort(found.begin(), found.end());
	wchar_t buf[64];
	myswprintf(buf, dataManager.GetSysString(COMPANION_STRING_FOUND), (int)found.size());
	stCompanionFound->setText(buf);
	if(found.size() > kMaxResults)
		found.resize(kMaxResults);
	for(const auto& f : found) {
		companionResults.push_back(f.second);
		lstCompanion->addItem(f.first.c_str());
		if(f.second == companionEditing)
			lstCompanion->setSelected((irr::s32)companionResults.size() - 1);
	}
}

void Game::RefreshCompanionEditor() {
	companionView.Request(COMPANION_SLOT_PREVIEW, companionEditing, companionStyleEditing);
	wchar_t hint[128];
	for(int i = 0; i < COMPANION_STYLE_COUNT; ++i) {
		btnCompanionStyle[i]->setPressed(i == companionStyleEditing);
		// stands won in story mode stay greyed out until their chapter is won
		int chapter = 0;
		bool locked = StoryRewardLocked(STORY_REWARD_STAND, i, &chapter);
		btnCompanionStyle[i]->setEnabled(!locked);
		btnCompanionStyle[i]->setText(dataManager.GetSysString(locked ? STORY_STRING_LOCKED : CompanionStyleString(i)));
		if(locked) {
			myswprintf(hint, dataManager.GetSysString(STORY_STRING_UNLOCK_HINT), chapter);
			btnCompanionStyle[i]->setToolTipText(hint);
		} else {
			btnCompanionStyle[i]->setToolTipText(L"");
		}
	}
	if(!companionEditing) {
		stCompanionName->setText(dataManager.GetSysString(COMPANION_STRING_NONE));
		return;
	}
	std::wstring text = dataManager.GetName(companionEditing);
	if(!imageManager.GetImageExists(companionEditing)) {
		text += L"\n";
		text += dataManager.GetSysString(COMPANION_STRING_NO_PICTURE);
	}
	stCompanionName->setText(text.c_str());
}

void Game::CloseCompanionEditor(bool save) {
	if(save) {
		gameConf.companion = companionEditing;
		gameConf.companion_style = companionStyleEditing;
		gameConf.show_companions = chkCompanionShow->isChecked();
		SaveConfig();
	}
	companionView.Request(COMPANION_SLOT_PREVIEW, 0, 0);
	HideElement(wCompanion);
	ShowElement(wMainMenu);
}

bool Game::OnCompanionEditorEvent(const irr::SEvent& event) {
	if(event.EventType != irr::EET_GUI_EVENT || !event.GUIEvent.Caller)
		return false;
	irr::s32 id = event.GUIEvent.Caller->getID();
	auto type = event.GUIEvent.EventType;
	if(type == irr::gui::EGET_BUTTON_CLICKED && id == BUTTON_COMPANION) {
		soundManager.PlaySoundEffect(SOUND_MENU);
		ShowCompanionEditor();
		return true;
	}
	if(!wCompanion || !wCompanion->isVisible())
		return false;
	if(type == irr::gui::EGET_EDITBOX_ENTER && id == EDITBOX_COMPANION_SEARCH) {
		SearchCompanions();
		return true;
	}
	if((type == irr::gui::EGET_LISTBOX_CHANGED || type == irr::gui::EGET_LISTBOX_SELECTED_AGAIN) && id == LISTBOX_COMPANION) {
		irr::s32 sel = lstCompanion->getSelected();
		if(sel >= 0 && sel < (irr::s32)companionResults.size()) {
			companionEditing = companionResults[sel];
			RefreshCompanionEditor();
		}
		return true;
	}
	if(type != irr::gui::EGET_BUTTON_CLICKED)
		return false;
	if(id >= BUTTON_COMPANION_STYLE && id < BUTTON_COMPANION_STYLE + COMPANION_STYLE_COUNT) {
		soundManager.PlaySoundEffect(SOUND_BUTTON);
		if(!StoryRewardLocked(STORY_REWARD_STAND, id - BUTTON_COMPANION_STYLE))
			companionStyleEditing = id - BUTTON_COMPANION_STYLE;
		RefreshCompanionEditor();
		return true;
	}
	switch(id) {
	case BUTTON_COMPANION_SEARCH:
		soundManager.PlaySoundEffect(SOUND_BUTTON);
		SearchCompanions();
		return true;
	case BUTTON_COMPANION_NONE:
		soundManager.PlaySoundEffect(SOUND_BUTTON);
		companionEditing = 0;
		lstCompanion->setSelected(-1);
		RefreshCompanionEditor();
		return true;
	case BUTTON_COMPANION_SAVE:
	case BUTTON_COMPANION_CANCEL:
		soundManager.PlaySoundEffect(SOUND_MENU);
		CloseCompanionEditor(id == BUTTON_COMPANION_SAVE);
		return true;
	}
	return false;
}

void Game::ShowCompanions(uint32_t mine, int mine_style, uint32_t opponent, int opponent_style) {
	companion_shown[0] = mine;
	companion_shown[1] = opponent;
	companion_style_shown[0] = ClampCompanionStyle(mine_style);
	companion_style_shown[1] = ClampCompanionStyle(opponent_style);
	companionView.Request(COMPANION_SLOT_ME, mine, companion_style_shown[0]);
	companionView.Request(COMPANION_SLOT_OPPONENT, opponent, companion_style_shown[1]);
}

// Beside the field, behind the cards: mine above my character, the opponent's under theirs.
void Game::DrawCompanions() {
	if(!gameConf.show_companions)
		return;
	// my profile panel grows when it has a frame (see DrawMisc): keep below it
	int panel_bottom = 51;
	if(irr::video::ITexture* frame = imageManager.GetBorder(border_shown[0], false)) {
		auto fsize = frame->getOriginalSize();
		panel_bottom = 6 + 303 * (irr::s32)fsize.Height / std::max<irr::s32>(1, (irr::s32)fsize.Width);
	}
	uint32_t now = device->getTimer()->getTime();
	CompanionRect mine = CompanionAreaMine(panel_bottom);
	CompanionRect opp = CompanionAreaOpponent();
	companionView.Draw(driver, COMPANION_SLOT_ME, now, Resize(mine.x1, mine.y1, mine.x2, mine.y2));
	companionView.Draw(driver, COMPANION_SLOT_OPPONENT, now, Resize(opp.x1, opp.y1, opp.x2, opp.y2));
}

}
