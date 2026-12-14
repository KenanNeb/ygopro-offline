#ifndef AVATAR_H
#define AVATAR_H

#include <cstdint>
#include <string>

namespace ygo {

// The player's own character from the character editor: one chosen option per category.
// The pictures are layers of the same canvas in textures/avatar/<category>/<n>.png.
enum AvatarCategory {
	AVATAR_OUTFIT = 0,
	AVATAR_HEAD,      // hair
	AVATAR_FACE,      // brows, nose, mouth
	AVATAR_EYES,
	AVATAR_GLASSES,   // option 0 = none
	AVATAR_EXTRAS,    // option 0 = none
	AVATAR_DISK,      // duel disk, option 0 = none
	AVATAR_SKIN,
	AVATAR_CATEGORY_COUNT
};

constexpr int AVATAR_MAX_OPTIONS = 15;           // 4 bits per category on the network
constexpr uint32_t AVATAR_NONE = 0xffffffffu;    // "no avatar" (old client or server)
constexpr int AVATAR_STRING_TITLE = 1560;        // strings.conf: window title, 1561.. category names
constexpr int AVATAR_STRING_CATEGORY = 1561;
constexpr int AVATAR_STRING_RANDOM = 1570;
constexpr int AVATAR_STRING_SAVE = 1571;
constexpr int AVATAR_STRING_CANCEL = 1572;
constexpr int AVATAR_STRING_MENU = 1573;
constexpr int AVATAR_STRING_COUNT = 1574;        // "%d / %d"
constexpr int AVATAR_STRING_MISSING = 1575;

// Folder name of a category under textures/avatar/, nullptr when out of range.
const char* AvatarCategoryFolder(int category);
// True for categories whose option 0 means "none" (no picture).
bool AvatarHasNone(int category);
// True when a category is best shown close up (head and face parts) in the item grid.
bool AvatarCloseUp(int category);

struct AvatarCounts {
	int count[AVATAR_CATEGORY_COUNT]{};
	int canvas_w{}, canvas_h{};
};
// textures/avatar/parts.conf ("key = value" lines). False when a category or the canvas is missing or invalid.
bool ParseAvatarParts(const char* text, AvatarCounts* out);

struct AvatarParts {
	uint8_t part[AVATAR_CATEGORY_COUNT]{0, 0, 0, 0, 0, 0, 1, 1};
	bool operator==(const AvatarParts& o) const;
	bool operator!=(const AvatarParts& o) const { return !(*this == o); }
};

// 4 bits per category (outfit in the lowest bits). Never equals AVATAR_NONE.
uint32_t PackAvatar(const AvatarParts& parts);
// False for AVATAR_NONE; options out of range for `counts` (when given) become 0.
bool UnpackAvatar(uint32_t code, AvatarParts* out, const AvatarCounts* counts = nullptr);
// Puts every option inside 0 .. count-1 (0 when the category has no options).
void ClampAvatar(AvatarParts* parts, const AvatarCounts& counts);

// system.conf value: "o,h,f,e,g,x,d,s" (the category order above). False (and `out` unchanged) when malformed.
bool ParseAvatarConfig(const char* text, AvatarParts* out);
std::string FormatAvatarConfig(const AvatarParts& parts);

// A random look; `seed` drives a small generator so tests can repeat it.
AvatarParts RandomAvatar(const AvatarCounts& counts, uint32_t seed);

// Order the layers are drawn in (back to front). Entries with back = true are the "<n>_back.png" pictures.
struct AvatarLayer {
	int category;
	bool back;
};
constexpr int AVATAR_LAYER_COUNT = 10;
extern const AvatarLayer kAvatarLayers[AVATAR_LAYER_COUNT];

}

#endif
