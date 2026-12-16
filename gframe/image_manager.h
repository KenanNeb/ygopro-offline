#ifndef IMAGEMANAGER_H
#define IMAGEMANAGER_H

// field background for Master Rule 4+ duels (system.conf field_style)
#define FIELD_STYLE_STADIUM		0	// the field painted in textures/bg.jpg + field3.png (Extra Monster Zones)
#define FIELD_STYLE_STANDARD	1	// textures/field-transparent3.png
#define FIELD_STYLE_DARK		2	// textures/field-transparent.png
#define FIELD_STYLE_LIGHT		3	// textures/field.png + field3.png
#define FIELD_STYLE_COUNT		4

#include <unordered_map>
#include <queue>
#include <mutex>
#include <irrTypes.h>

namespace irr {
	class IrrlichtDevice;
	namespace io {
		class IFileSystem;
	}
	namespace video {
		class IImage;
		class ITexture;
		class IVideoDriver;
	}
}

namespace ygo {

class ImageManager {
private:
	irr::video::ITexture* addTexture(const char* name, irr::video::IImage* srcimg, irr::s32 width, irr::s32 height);
public:
	bool Initial();
	void SetDevice(irr::IrrlichtDevice* dev);
	void ClearTexture();
	void ResizeTexture();
	irr::video::ITexture* GetTextureFromFile(const char* file, irr::s32 width, irr::s32 height);
	// profile frame textures/borders/<index>.png, or "<index> 2.png" (mirrored, for the opponent); null when missing
	irr::video::ITexture* GetBorder(int index, bool mirrored);
	// rank badge textures/ranks/..., rank 1..21; null when missing or rank < 1
	irr::video::ITexture* GetRank(int rank);
	irr::video::IImage* GetImage(int code, irr::s32 targetWidth = 0, irr::s32 targetHeight = 0);
	// true when expansions/pics/<code>.jpg or pics/<code>.jpg is there
	bool GetImageExists(int code);
	irr::video::ITexture* GetTexture(int code, irr::s32 width, irr::s32 height);
	irr::video::ITexture* GetTexture(int code, bool fit = false);
	irr::video::ITexture* GetBigPicture(int code, float zoom);
	irr::video::ITexture* GetTextureThumb(int code);
	irr::video::ITexture* GetTextureField(int code);
	irr::video::ITexture* GetTextureButton(int code, bool defense = false);
	static void LoadThumbThread();

	std::unordered_map<int, irr::video::ITexture*> tMap[2];
	std::unordered_map<int, irr::video::ITexture*> tThumb;
	std::unordered_map<int, irr::video::ITexture*> tRanks;
	std::unordered_map<int, irr::video::ITexture*> tBorders;	// key index * 2 + mirrored, kept for the whole run
	std::unordered_map<int, irr::video::ITexture*> tFields;
	std::unordered_map<int, irr::video::ITexture*> tButton;
	std::unordered_map<int, irr::video::ITexture*> tButtonDefense;
	std::unordered_map<int, irr::video::IImage*> tThumbLoading;
	std::queue<int> tThumbLoadingCodes;
	std::mutex tThumbLoadingMutex;
	bool tThumbLoadingThreadRunning;
	irr::IrrlichtDevice* device;
	irr::video::IVideoDriver* driver;
	irr::io::IFileSystem* irrFileSystem;
	irr::video::ITexture* tCover[2];
	irr::video::ITexture* tButtonFacedown[2];
	irr::video::ITexture* tButtonFacedownDefense[2];
	irr::video::ITexture* tUnknown;
	irr::video::ITexture* tUnknownFit;
	irr::video::ITexture* tUnknownThumb;
	irr::video::ITexture* tBigPicture;
	irr::video::ITexture* tLoading;
	irr::video::ITexture* tAct;
	irr::video::ITexture* tAttack;
	irr::video::ITexture* tNegated;
	irr::video::ITexture* tChain;
	irr::video::ITexture* tNumber;
	irr::video::ITexture* tLPFrame;
	irr::video::ITexture* tLegend{};
	irr::video::ITexture* tRush{};
	irr::video::ITexture* tLPBar;
	irr::video::ITexture* tMask;
	irr::video::ITexture* tEquip;
	irr::video::ITexture* tTarget;
	irr::video::ITexture* tChainTarget;
	irr::video::ITexture* tLim;
	irr::video::ITexture* tOT;
	irr::video::ITexture* tHand[3];
	irr::video::ITexture* tBackGround;
	irr::video::ITexture* tBackGround_menu;
	irr::video::ITexture* tBackGround_deck;
	irr::video::ITexture* tField[2];
	irr::video::ITexture* tFieldTransparent[2];
	// drawn over the Master Rule 4+ field: field3.png (the Extra Monster Zones) for field.png, else none
	irr::video::ITexture* tFieldOverlay{};
	// FIELD_STYLE_*: which field texture Master Rule 4+ duels use
	void SetFieldStyle(int style);
};

extern ImageManager imageManager;

}

#endif // IMAGEMANAGER_H
