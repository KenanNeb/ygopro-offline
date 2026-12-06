#ifndef YGOPRO_PLAIN_READ_FILE_H
#define YGOPRO_PLAIN_READ_FILE_H

// A minimal irr::io::IReadFile over a plain FILE*.
// Used when no Irrlicht file system exists (the headless server), so that
// DataManager and DeckManager can read cards.cdb, decks and scripts from disk.

#include <cstdio>
#include <IReadFile.h>
#include <IFileSystem.h>
#include "file_system.h"

namespace ygo {

class PlainReadFile : public irr::io::IReadFile {
public:
	static PlainReadFile* Open(const char* path) {
		FILE* fp = myfopen(path, "rb");
		if (!fp)
			return nullptr;
		return new PlainReadFile(fp, path);
	}
	~PlainReadFile() override {
		if (fp_)
			std::fclose(fp_);
	}
	size_t read(void* buffer, size_t sizeToRead) override {
		return std::fread(buffer, 1, sizeToRead, fp_);
	}
	bool seek(long finalPos, bool relativeMovement = false) override {
		return std::fseek(fp_, finalPos, relativeMovement ? SEEK_CUR : SEEK_SET) == 0;
	}
	long getSize() const override {
		return size_;
	}
	long getPos() const override {
		return std::ftell(fp_);
	}
	const irr::io::path& getFileName() const override {
		return name_;
	}

private:
	PlainReadFile(FILE* fp, const char* path) : fp_(fp), name_(path) {
		std::fseek(fp_, 0, SEEK_END);
		size_ = std::ftell(fp_);
		std::fseek(fp_, 0, SEEK_SET);
	}
	FILE* fp_{};
	long size_{};
	irr::io::path name_;
};

// Opens a file through Irrlicht when its file system exists (expansion archives included),
// otherwise straight from disk.
inline irr::io::IReadFile* OpenReadFile(irr::io::IFileSystem* fs, const char* path) {
	if (fs)
		return fs->createAndOpenFile(path);
	return PlainReadFile::Open(path);
}

}

#endif // YGOPRO_PLAIN_READ_FILE_H
