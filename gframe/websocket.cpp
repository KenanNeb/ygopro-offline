#include "websocket.h"
#include <cctype>
#include <cstring>

namespace ygo {
namespace websocket {

namespace {

const char GUID[] = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11";
const size_t MAX_REQUEST = 8192;

inline uint32_t Rol(uint32_t v, int n) { return (v << n) | (v >> (32 - n)); }

void Sha1(const unsigned char* data, size_t len, unsigned char out[20]) {
	uint32_t h[5] = { 0x67452301, 0xEFCDAB89, 0x98BADCFE, 0x10325476, 0xC3D2E1F0 };
	std::vector<unsigned char> msg(data, data + len);
	msg.push_back(0x80);
	while (msg.size() % 64 != 56)
		msg.push_back(0);
	uint64_t bits = static_cast<uint64_t>(len) * 8;
	for (int i = 7; i >= 0; --i)
		msg.push_back(static_cast<unsigned char>(bits >> (i * 8)));
	for (size_t off = 0; off < msg.size(); off += 64) {
		uint32_t w[80];
		for (int i = 0; i < 16; ++i)
			w[i] = (uint32_t)msg[off + i * 4] << 24 | (uint32_t)msg[off + i * 4 + 1] << 16 | (uint32_t)msg[off + i * 4 + 2] << 8 | msg[off + i * 4 + 3];
		for (int i = 16; i < 80; ++i)
			w[i] = Rol(w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16], 1);
		uint32_t a = h[0], b = h[1], c = h[2], d = h[3], e = h[4];
		for (int i = 0; i < 80; ++i) {
			uint32_t f, k;
			if (i < 20) { f = (b & c) | (~b & d); k = 0x5A827999; }
			else if (i < 40) { f = b ^ c ^ d; k = 0x6ED9EBA1; }
			else if (i < 60) { f = (b & c) | (b & d) | (c & d); k = 0x8F1BBCDC; }
			else { f = b ^ c ^ d; k = 0xCA62C1D6; }
			uint32_t t = Rol(a, 5) + f + e + k + w[i];
			e = d; d = c; c = Rol(b, 30); b = a; a = t;
		}
		h[0] += a; h[1] += b; h[2] += c; h[3] += d; h[4] += e;
	}
	for (int i = 0; i < 5; ++i)
		for (int j = 0; j < 4; ++j)
			out[i * 4 + j] = static_cast<unsigned char>(h[i] >> (24 - j * 8));
}

std::string Base64(const unsigned char* data, size_t len) {
	static const char table[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
	std::string out;
	for (size_t i = 0; i < len; i += 3) {
		uint32_t v = data[i] << 16;
		if (i + 1 < len) v |= data[i + 1] << 8;
		if (i + 2 < len) v |= data[i + 2];
		out += table[(v >> 18) & 63];
		out += table[(v >> 12) & 63];
		out += i + 1 < len ? table[(v >> 6) & 63] : '=';
		out += i + 2 < len ? table[v & 63] : '=';
	}
	return out;
}

std::string Lower(std::string s) {
	for (auto& ch : s)
		ch = static_cast<char>(std::tolower(static_cast<unsigned char>(ch)));
	return s;
}

std::string Trim(const std::string& s) {
	size_t a = s.find_first_not_of(" \t");
	if (a == std::string::npos)
		return "";
	size_t b = s.find_last_not_of(" \t");
	return s.substr(a, b - a + 1);
}

const char BAD_REQUEST[] = "HTTP/1.1 400 Bad Request\r\nConnection: close\r\nContent-Length: 0\r\n\r\n";

}

bool LooksLikeHandshake(const unsigned char* data, size_t len) {
	return len >= 4 && std::memcmp(data, "GET ", 4) == 0;
}

std::string AcceptKey(const std::string& key) {
	std::string text = key + GUID;
	unsigned char digest[20];
	Sha1(reinterpret_cast<const unsigned char*>(text.data()), text.size(), digest);
	return Base64(digest, sizeof digest);
}

HandshakeResult Handshake(const unsigned char* data, size_t len, size_t* consumed, std::string* response) {
	const char* text = reinterpret_cast<const char*>(data);
	std::string head(text, len < MAX_REQUEST ? len : MAX_REQUEST);
	size_t end = head.find("\r\n\r\n");
	if (end == std::string::npos) {
		if (len >= MAX_REQUEST) {
			*response = BAD_REQUEST;
			return HandshakeResult::Bad;
		}
		return HandshakeResult::NeedMore;
	}
	*consumed = end + 4;
	head.resize(end);
	std::string key;
	bool upgrade = false;
	size_t pos = head.find("\r\n");
	while (pos != std::string::npos && pos < head.size()) {
		size_t next = head.find("\r\n", pos + 2);
		std::string line = head.substr(pos + 2, next == std::string::npos ? std::string::npos : next - pos - 2);
		size_t colon = line.find(':');
		if (colon != std::string::npos) {
			std::string name = Lower(Trim(line.substr(0, colon)));
			std::string value = Trim(line.substr(colon + 1));
			if (name == "upgrade" && Lower(value).find("websocket") != std::string::npos)
				upgrade = true;
			else if (name == "sec-websocket-key")
				key = value;
		}
		pos = next;
	}
	if (!upgrade || key.empty()) {
		*response = BAD_REQUEST;
		return HandshakeResult::Bad;
	}
	*response = "HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: "
		+ AcceptKey(key) + "\r\n\r\n";
	return HandshakeResult::Ok;
}

size_t FrameHeader(size_t len, unsigned char opcode, unsigned char* out) {
	out[0] = static_cast<unsigned char>(0x80 | opcode);
	if (len < 126) {
		out[1] = static_cast<unsigned char>(len);
		return 2;
	}
	if (len <= 0xffff) {
		out[1] = 126;
		out[2] = static_cast<unsigned char>(len >> 8);
		out[3] = static_cast<unsigned char>(len);
		return 4;
	}
	out[1] = 127;
	for (int i = 0; i < 8; ++i)
		out[2 + i] = static_cast<unsigned char>(static_cast<uint64_t>(len) >> (56 - i * 8));
	return 10;
}

DecodeResult Decode(const unsigned char* data, size_t len, std::vector<unsigned char>* payload, size_t max_frame) {
	DecodeResult r;
	size_t off = 0;
	while (len - off >= 2) {
		unsigned char b0 = data[off], b1 = data[off + 1];
		unsigned char opcode = b0 & 0x0f;
		bool masked = (b1 & 0x80) != 0;
		uint64_t plen = b1 & 0x7f;
		size_t head = 2;
		if (plen == 126) {
			if (len - off < 4)
				break;
			plen = (uint64_t)data[off + 2] << 8 | data[off + 3];
			head = 4;
		} else if (plen == 127) {
			if (len - off < 10)
				break;
			plen = 0;
			for (int i = 0; i < 8; ++i)
				plen = plen << 8 | data[off + 2 + i];
			head = 10;
		}
		if (!masked || (b0 & 0x70) || plen > max_frame || (opcode >= 0x8 && plen > 125)) {
			r.error = true;
			return r;
		}
		if (len - off < head + 4 + plen)
			break;
		const unsigned char* mask = data + off + head;
		const unsigned char* body = mask + 4;
		std::vector<unsigned char> bytes(static_cast<size_t>(plen));
		for (size_t i = 0; i < plen; ++i)
			bytes[i] = body[i] ^ mask[i & 3];
		off += head + 4 + static_cast<size_t>(plen);
		switch (opcode) {
		case OP_CONTINUATION:
		case OP_TEXT:
		case OP_BINARY:
			payload->insert(payload->end(), bytes.begin(), bytes.end());
			break;
		case OP_PING: {
			unsigned char h[10];
			size_t hl = FrameHeader(bytes.size(), OP_PONG, h);
			r.control.insert(r.control.end(), h, h + hl);
			r.control.insert(r.control.end(), bytes.begin(), bytes.end());
			break;
		}
		case OP_PONG:
			break;
		case OP_CLOSE: {
			unsigned char h[10];
			size_t hl = FrameHeader(0, OP_CLOSE, h);
			r.control.insert(r.control.end(), h, h + hl);
			r.close = true;
			r.consumed = off;
			return r;
		}
		default:
			r.error = true;
			return r;
		}
	}
	r.consumed = off;
	return r;
}

}
}
