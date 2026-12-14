// Tests for the character editor's data: the saved look, its network code and textures/avatar/parts.conf.
// Build and run from the repo root:
//   g++ -std=c++14 -Wall -I gframe -o /tmp/avatar_test tools/tests/avatar_test.cpp gframe/avatar.cpp && /tmp/avatar_test
#include <cstdio>
#include <cstring>
#include <string>
#include "avatar.h"

static int failures = 0;
#define CHECK(cond) do { if(!(cond)) { std::printf("FAIL line %d: %s\n", __LINE__, #cond); ++failures; } } while(0)

static std::string ReadFile(const char* path) {
	std::string text;
	FILE* fp = std::fopen(path, "rb");
	if(!fp)
		return text;
	char buf[1024];
	size_t n;
	while((n = std::fread(buf, 1, sizeof buf, fp)) > 0)
		text.append(buf, n);
	std::fclose(fp);
	return text;
}

int main() {
	using namespace ygo;
	// parts.conf
	AvatarCounts counts;
	CHECK(ParseAvatarParts("canvas = 256 512\noutfit = 8\nhead = 8\nface = 6\neyes = 6\nglasses = 6\nextras = 7\ndisk = 6\nskin = 6\n", &counts));
	CHECK(counts.canvas_w == 256 && counts.canvas_h == 512);
	CHECK(counts.count[AVATAR_OUTFIT] == 8 && counts.count[AVATAR_SKIN] == 6);
	AvatarCounts bad;
	CHECK(!ParseAvatarParts("canvas = 256 512\noutfit = 8\n", &bad));                  // categories missing
	CHECK(!ParseAvatarParts("outfit = 8\nhead = 8\nface = 6\neyes = 6\nglasses = 6\nextras = 7\ndisk = 6\nskin = 6\n", &bad));  // no canvas
	CHECK(!ParseAvatarParts("canvas = 256 512\noutfit = 16\nhead = 8\nface = 6\neyes = 6\nglasses = 6\nextras = 7\ndisk = 6\nskin = 6\n", &bad));  // too many to send
	CHECK(!ParseAvatarParts(nullptr, &bad));
	// the shipped file parses
	std::string shipped = ReadFile("textures/avatar/parts.conf");
	AvatarCounts real;
	CHECK(!shipped.empty() && ParseAvatarParts(shipped.c_str(), &real));
	for(int c = 0; c < AVATAR_CATEGORY_COUNT; ++c)
		CHECK(real.count[c] >= 2 && real.count[c] <= AVATAR_MAX_OPTIONS);

	// network code round trip
	AvatarParts look;
	look.part[AVATAR_OUTFIT] = 7;
	look.part[AVATAR_HEAD] = 3;
	look.part[AVATAR_GLASSES] = 0;
	look.part[AVATAR_SKIN] = 5;
	uint32_t code = PackAvatar(look);
	CHECK(code != AVATAR_NONE);
	CHECK((code & 0xf) == 7 && ((code >> 4) & 0xf) == 3);
	AvatarParts back;
	CHECK(UnpackAvatar(code, &back));
	CHECK(back == look);
	CHECK(!UnpackAvatar(AVATAR_NONE, &back));
	// the largest options still never make AVATAR_NONE
	AvatarParts max;
	for(auto& p : max.part)
		p = AVATAR_MAX_OPTIONS - 1;
	CHECK(PackAvatar(max) != AVATAR_NONE);
	// options the receiver does not have become 0 instead of a missing picture
	look.part[AVATAR_OUTFIT] = 12;
	CHECK(UnpackAvatar(PackAvatar(look), &back, &counts));
	CHECK(back.part[AVATAR_OUTFIT] == 0 && back.part[AVATAR_HEAD] == 3);
	// a nibble of 15 (never sent) reads as 0
	CHECK(UnpackAvatar(0x0000000fu, &back));
	CHECK(back.part[AVATAR_OUTFIT] == 0);

	// system.conf value
	AvatarParts saved;
	CHECK(ParseAvatarConfig("3,4,1,0,4,4,5,4", &saved));
	CHECK(FormatAvatarConfig(saved) == "3,4,1,0,4,4,5,4");
	CHECK(ParseAvatarConfig(" 1, 2 ,3,4,5,6,0,2 ", &saved));
	CHECK(saved.part[AVATAR_FACE] == 3 && saved.part[AVATAR_SKIN] == 2);
	AvatarParts untouched = saved;
	CHECK(!ParseAvatarConfig("1,2,3", &saved));                 // too few
	CHECK(!ParseAvatarConfig("1,2,3,4,5,6,7,8,9", &saved));     // too many
	CHECK(!ParseAvatarConfig("1,2,3,4,5,6,7,x", &saved));       // not a number
	CHECK(!ParseAvatarConfig("1,2,3,4,5,6,7,99", &saved));      // out of range
	CHECK(!ParseAvatarConfig("", &saved));
	CHECK(saved == untouched);
	AvatarParts def;
	CHECK(FormatAvatarConfig(def) == "0,0,0,0,0,0,1,1");

	// clamping and random looks stay inside the counts and repeat for the same seed
	AvatarParts wild;
	for(auto& p : wild.part)
		p = 13;
	ClampAvatar(&wild, counts);
	for(int c = 0; c < AVATAR_CATEGORY_COUNT; ++c)
		CHECK(wild.part[c] == 0);
	bool differs = false;
	for(uint32_t seed = 1; seed < 200; ++seed) {
		AvatarParts r = RandomAvatar(counts, seed);
		for(int c = 0; c < AVATAR_CATEGORY_COUNT; ++c)
			CHECK(r.part[c] < counts.count[c]);
		CHECK(r == RandomAvatar(counts, seed));
		if(r != RandomAvatar(counts, seed + 1))
			differs = true;
	}
	CHECK(differs);

	// categories
	CHECK(std::strcmp(AvatarCategoryFolder(AVATAR_DISK), "disk") == 0);
	CHECK(AvatarCategoryFolder(AVATAR_CATEGORY_COUNT) == nullptr);
	CHECK(AvatarHasNone(AVATAR_GLASSES) && !AvatarHasNone(AVATAR_OUTFIT));
	CHECK(AvatarCloseUp(AVATAR_HEAD) && !AvatarCloseUp(AVATAR_OUTFIT));
	// layers: every category is drawn, back pictures before the body
	bool drawn[AVATAR_CATEGORY_COUNT]{};
	for(int i = 0; i < AVATAR_LAYER_COUNT; ++i) {
		drawn[kAvatarLayers[i].category] = true;
		if(kAvatarLayers[i].back)
			CHECK(i < 2);
	}
	for(bool d : drawn)
		CHECK(d);

	if(failures) {
		std::printf("%d failure(s)\n", failures);
		return 1;
	}
	std::printf("avatar_test: all passed\n");
	return 0;
}
