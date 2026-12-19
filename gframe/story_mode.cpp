// Story mode (main menu > Story): our own short campaign, one duel per chapter against the built-in computer
// opponent (duel_ai.cpp), each chapter open once the one before it is won. The chapters, decks and texts are
// in story/ (format in story_data.h); the progress is story_progress in system.conf.
// A story duel is an ordinary bot room: the player picks a deck in the room as usual, and when the duel ends
// the game comes back to this window, which shows the result and gives the first win's rewards.
#include <fstream>
#include <sstream>
#include "game.h"
#include "data_manager.h"
#include "sound_manager.h"
#include "deck_manager.h"
#include "duelclient.h"
#include "netserver.h"
#include "file_system.h"

namespace ygo {

static std::string ReadTextFile(const std::string& path) {
	std::ifstream in(path, std::ios::binary);
	if(!in)
		return std::string();
	std::ostringstream os;
	os << in.rdbuf();
	return os.str();
}

void Game::LoadStory() {
	std::string error;
	storyReady = ParseStoryBook(ReadTextFile("story/story.conf"), &storyBook, &error);
	if(!storyReady && !error.empty())
		ErrorLog(("story/story.conf: " + error).c_str());
	storyTexts.clear();
	storyTextsEnglish.clear();
	ParseStoryTexts(ReadTextFile("story/text/en.conf"), &storyTextsEnglish);
	if(std::strcmp(gameConf.language, "en"))
		ParseStoryTexts(ReadTextFile(std::string("story/text/") + gameConf.language + ".conf"), &storyTexts);
	gameConf.story_progress = storyReady ? ClampStoryProgress(gameConf.story_progress, storyBook) : 0;
}

std::wstring Game::StoryW(const std::string& key) const {
	return BufferIO::DecodeUTF8String(StoryText(storyTexts, storyTextsEnglish, key));
}

bool Game::StoryRewardLocked(StoryRewardKind kind, int option, int* chapter) const {
	if(!storyReady)
		return false;
	int locking = StoryLockingChapter(storyBook, kind, option);
	if(chapter)
		*chapter = locking;
	return !StoryRewardUnlocked(storyBook, kind, option, gameConf.story_progress);
}

// One line per reward of a chapter's first win.
std::wstring Game::StoryRewardText(int chapter) const {
	std::wstring text;
	if(chapter < 0 || chapter >= storyBook.Count())
		return text;
	const StoryChapter& c = storyBook.chapters[chapter];
	wchar_t buf[256];
	if(!c.reward_deck.empty()) {
		std::wstring name = StoryW(std::to_string(chapter + 1) + ".name");
		myswprintf(buf, dataManager.GetSysString(STORY_STRING_REWARD_DECK), name.c_str());
		text += buf;
	}
	if(c.stand >= 0) {
		if(!text.empty())
			text += L"\n";
		myswprintf(buf, dataManager.GetSysString(STORY_STRING_REWARD_STAND), dataManager.GetSysString(CompanionStyleString(c.stand)));
		text += buf;
	}
	if(c.disk >= 0) {
		if(!text.empty())
			text += L"\n";
		text += dataManager.GetSysString(STORY_STRING_REWARD_DISK);
	}
	return text;
}

void Game::InitStoryWindow() {
	wStory = env->addWindow(irr::core::rect<irr::s32>(162, 70, 862, 570), false, dataManager.GetSysString(STORY_STRING_MENU));
	wStory->getCloseButton()->setVisible(false);
	wStory->setVisible(false);
	lstStoryChapters = env->addListBox(irr::core::rect<irr::s32>(15, 30, 245, 440), wStory, LISTBOX_STORY_CHAPTERS, true);
	lstStoryChapters->setItemHeight(24);
	stStoryHeader = env->addStaticText(L"", irr::core::rect<irr::s32>(260, 30, 685, 95), false, true, wStory);
	stStoryText = env->addStaticText(L"", irr::core::rect<irr::s32>(260, 100, 685, 340), false, true, wStory);
	stStoryReward = env->addStaticText(L"", irr::core::rect<irr::s32>(260, 345, 685, 440), false, true, wStory);
	stStorySeals = env->addStaticText(L"", irr::core::rect<irr::s32>(15, 452, 245, 478), false, false, wStory);
	btnStoryStart = env->addButton(irr::core::rect<irr::s32>(455, 450, 565, 480), wStory, BUTTON_STORY_START, dataManager.GetSysString(STORY_STRING_START));
	env->addButton(irr::core::rect<irr::s32>(575, 450, 685, 480), wStory, BUTTON_STORY_BACK, dataManager.GetSysString(STORY_STRING_BACK));
}

void Game::ShowStory() {
	if(!storyReady) {
		env->addMessageBox(L"", dataManager.GetSysString(STORY_STRING_MISSING));
		return;
	}
	story_active = true;
	lstStoryChapters->setSelected(-1);
	RefreshStory();
	HideElement(wMainMenu);
	ShowElement(wStory);
}

// The chapter list, and the selected chapter's texts on the right.
void Game::RefreshStory() {
	if(!storyReady)
		return;
	int progress = gameConf.story_progress;
	int count = storyBook.Count();
	int sel = lstStoryChapters->getSelected();
	if(sel < 0 || sel >= count)
		sel = progress < count ? progress : count - 1;   // the next chapter to win
	wchar_t buf[512];
	lstStoryChapters->clear();
	for(int i = 0; i < count; ++i) {
		if(!StoryChapterOpen(i, progress))
			myswprintf(buf, L"%d. %ls", i + 1, dataManager.GetSysString(STORY_STRING_LOCKED));
		else if(StoryChapterWon(i, progress))
			myswprintf(buf, L"%d. %ls  %ls", i + 1, StoryW(std::to_string(i + 1) + ".name").c_str(), dataManager.GetSysString(STORY_STRING_DONE));
		else
			myswprintf(buf, L"%d. %ls", i + 1, StoryW(std::to_string(i + 1) + ".name").c_str());
		lstStoryChapters->addItem(buf);
	}
	lstStoryChapters->setSelected(sel);
	wStory->setText(StoryW("title").c_str());
	myswprintf(buf, dataManager.GetSysString(STORY_STRING_SEALS), progress, count);
	stStorySeals->setText(buf);
	const std::string n = std::to_string(sel + 1);
	const bool open = StoryChapterOpen(sel, progress);
	btnStoryStart->setEnabled(open);
	if(!open) {
		myswprintf(buf, L"%d. %ls", sel + 1, dataManager.GetSysString(STORY_STRING_LOCKED));
		stStoryHeader->setText(buf);
		stStoryText->setText(dataManager.GetSysString(STORY_STRING_LOCKED_HINT));
		stStoryReward->setText(L"");
		return;
	}
	const StoryChapter& c = storyBook.chapters[sel];
	std::wstring header = StoryW(n + ".name") + L", " + StoryW(n + ".title") + L"\n" + StoryW(n + ".place") + L"\n"
		+ dataManager.GetSysString(1395 + c.level);
	stStoryHeader->setText(header.c_str());
	std::wstring text;
	if(sel == 0)
		text = StoryW("prologue") + L"\n\n";
	text += StoryW(n + ".intro");
	if(progress >= count && sel == count - 1)
		text += L"\n\n" + StoryW("complete");
	stStoryText->setText(text.c_str());
	std::wstring reward = dataManager.GetSysString(STORY_STRING_REWARD);
	reward += L"\n" + StoryRewardText(sel);
	if(StoryChapterWon(sel, progress)) {
		reward += L"\n";
		reward += dataManager.GetSysString(STORY_STRING_REPLAY_NOTE);
	}
	stStoryReward->setText(reward.c_str());
}

// Starts a bot room with the chapter's opponent, as Single Mode > Computer does.
bool Game::StartStoryChapter(int chapter) {
	if(!storyReady || chapter < 0 || chapter >= storyBook.Count() || !StoryChapterOpen(chapter, gameConf.story_progress))
		return false;
	const StoryChapter& c = storyBook.chapters[chapter];
	std::string text = ReadTextFile("story/decks/" + c.deck);
	std::istringstream stream(text);
	Deck deck;
	if(!text.empty())
		DeckManager::LoadDeckFromStream(deck, stream);
	if(deck.main.empty()) {
		soundManager.PlaySoundEffect(SOUND_INFO);
		env->addMessageBox(L"", dataManager.GetSysString(STORY_STRING_MISSING));
		return false;
	}
	std::vector<uint32_t> codes;
	for(const auto& card : deck.main)
		codes.push_back(card->code);
	for(const auto& card : deck.extra)
		codes.push_back(card->code);
	uint32_t mainc = (uint32_t)codes.size();
	std::wstring name = StoryW(std::to_string(chapter + 1) + ".name");
	NetServer::SetAIOpponent(c.level, codes, mainc, name.c_str());
	bot_mode = true;
	show_host_ips = false;
	story_active = true;
	story_chapter = chapter;
	story_result = 0;
	constexpr unsigned int localhost = 0x7f000001;
	unsigned short port = 0;
	if(!NetServer::StartServer(0, localhost, &port, false)) {
		story_chapter = -1;
		soundManager.PlaySoundEffect(SOUND_INFO);
		env->addMessageBox(L"", dataManager.GetSysString(1402));
		return false;
	}
	pending_bot_executable.clear();
	pending_bot_args.clear();
	if(!DuelClient::StartClient(localhost, port)) {
		NetServer::StopServer();
		story_chapter = -1;
		soundManager.PlaySoundEffect(SOUND_INFO);
		env->addMessageBox(L"", dataManager.GetSysString(1402));
		return false;
	}
	btnStoryStart->setEnabled(false);
	return true;
}

// After a story duel: on a win, move the story on and give the first win's rewards; then say how it went.
void Game::FinishStoryDuel() {
	int chapter = story_chapter;
	int result = story_result;
	story_chapter = -1;
	story_result = 0;
	if(!storyReady || chapter < 0 || chapter >= storyBook.Count() || !result)
		return;
	const std::string n = std::to_string(chapter + 1);
	std::wstring text;
	if(result == 1) {
		int progress = gameConf.story_progress;
		bool first = StoryFirstWin(chapter, progress);
		gameConf.story_progress = ClampStoryProgress(StoryProgressAfterWin(chapter, progress), storyBook);
		if(first) {
			const StoryChapter& c = storyBook.chapters[chapter];
			if(!c.reward_deck.empty()) {
				// the opponent's deck, as it is in story/decks, joins the player's decks under deck/Story
				std::string folder = std::string("./deck/") + STORY_DECK_FOLDER;
				FileSystem::MakeDir(folder.c_str());
				std::string deck = ReadTextFile("story/decks/" + c.deck);
				std::ofstream out(folder + "/" + c.reward_deck + ".ydk", std::ios::binary);
				out << deck;
			}
			SaveConfig();
		}
		text = StoryW(n + ".win");
		std::wstring reward = StoryRewardText(chapter);
		if(first && !reward.empty()) {
			text += L"\n\n";
			text += dataManager.GetSysString(STORY_STRING_GOT);
			text += L"\n" + reward;
		}
		if(first && gameConf.story_progress >= storyBook.Count())
			text += L"\n\n" + StoryW("complete");
		soundManager.PlaySoundEffect(SOUND_INFO);
		env->addMessageBox(dataManager.GetSysString(STORY_STRING_WON), text.c_str());
	} else {
		text = StoryW(n + ".lose");
		env->addMessageBox(dataManager.GetSysString(STORY_STRING_LOST), text.c_str());
	}
	lstStoryChapters->setSelected(-1);
	RefreshStory();
}

void Game::ShowBotMenu() {
	if(story_active) {
		FinishStoryDuel();
		RefreshStory();
		ShowElement(wStory);
	} else {
		ShowElement(wSinglePlay);
	}
}

bool Game::OnStoryEvent(const irr::SEvent& event) {
	if(event.EventType != irr::EET_GUI_EVENT || !event.GUIEvent.Caller)
		return false;
	irr::s32 id = event.GUIEvent.Caller->getID();
	auto type = event.GUIEvent.EventType;
	if(type == irr::gui::EGET_BUTTON_CLICKED && id == BUTTON_STORY) {
		soundManager.PlaySoundEffect(SOUND_MENU);
		ShowStory();
		return true;
	}
	if(!wStory || !wStory->isVisible())
		return false;
	if(type == irr::gui::EGET_LISTBOX_CHANGED && id == LISTBOX_STORY_CHAPTERS) {
		RefreshStory();
		return true;
	}
	if(type == irr::gui::EGET_LISTBOX_SELECTED_AGAIN && id == LISTBOX_STORY_CHAPTERS) {
		if(btnStoryStart->isEnabled()) {
			soundManager.PlaySoundEffect(SOUND_BUTTON);
			StartStoryChapter(lstStoryChapters->getSelected());
		}
		return true;
	}
	if(type != irr::gui::EGET_BUTTON_CLICKED)
		return false;
	switch(id) {
	case BUTTON_STORY_START:
		soundManager.PlaySoundEffect(SOUND_BUTTON);
		StartStoryChapter(lstStoryChapters->getSelected());
		return true;
	case BUTTON_STORY_BACK:
		soundManager.PlaySoundEffect(SOUND_MENU);
		story_active = false;
		HideElement(wStory);
		ShowElement(wMainMenu);
		return true;
	}
	return false;
}

}
