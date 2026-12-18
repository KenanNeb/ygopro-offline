// Checks of gframe/websocket.cpp: the handshake answer, frame reading and frame headers.
#include "websocket.h"
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>

using namespace ygo::websocket;

static int failures = 0;
#define CHECK(cond) do { if(!(cond)) { std::printf("FAIL %s:%d %s\n", __FILE__, __LINE__, #cond); ++failures; } } while(0)

static std::vector<unsigned char> Masked(unsigned char opcode, const std::string& body, bool fin = true) {
	std::vector<unsigned char> f;
	f.push_back((fin ? 0x80 : 0) | opcode);
	const unsigned char mask[4] = { 0x12, 0x34, 0x56, 0x78 };
	if (body.size() < 126) f.push_back(0x80 | (unsigned char)body.size());
	else { f.push_back(0x80 | 126); f.push_back((unsigned char)(body.size() >> 8)); f.push_back((unsigned char)body.size()); }
	f.insert(f.end(), mask, mask + 4);
	for (size_t i = 0; i < body.size(); ++i) f.push_back((unsigned char)body[i] ^ mask[i & 3]);
	return f;
}

int main() {
	// RFC 6455 section 1.3 example.
	CHECK(AcceptKey("dGhlIHNhbXBsZSBub25jZQ==") == "s3pPLMBiTxaQ9kYGzzhZRbK+xOo=");

	const char* req = "GET /duel HTTP/1.1\r\nHost: x\r\nUpgrade: WebSocket\r\nConnection: Upgrade\r\n"
		"Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\nSec-WebSocket-Version: 13\r\n\r\nEXTRA";
	size_t used = 0;
	std::string resp;
	CHECK(LooksLikeHandshake((const unsigned char*)req, std::strlen(req)));
	CHECK(Handshake((const unsigned char*)req, 20, &used, &resp) == HandshakeResult::NeedMore);
	CHECK(Handshake((const unsigned char*)req, std::strlen(req), &used, &resp) == HandshakeResult::Ok);
	CHECK(used == std::strlen(req) - 5);
	CHECK(resp.find("101 Switching Protocols") != std::string::npos);
	CHECK(resp.find("Sec-WebSocket-Accept: s3pPLMBiTxaQ9kYGzzhZRbK+xOo=\r\n") != std::string::npos);

	const char* plain = "GET / HTTP/1.1\r\nHost: x\r\n\r\n";
	CHECK(Handshake((const unsigned char*)plain, std::strlen(plain), &used, &resp) == HandshakeResult::Bad);
	const unsigned char ygo[] = { 0x29, 0x00, 0x10 };
	CHECK(!LooksLikeHandshake(ygo, sizeof ygo));

	// Two data frames, the first split in two parts, then a ping, then half of a frame.
	std::vector<unsigned char> in;
	auto a = Masked(OP_BINARY, "ab", false), b = Masked(OP_CONTINUATION, "cd"), p = Masked(OP_PING, "hi");
	std::string big(300, 'z');
	auto c = Masked(OP_BINARY, big);
	in.insert(in.end(), a.begin(), a.end());
	in.insert(in.end(), b.begin(), b.end());
	in.insert(in.end(), p.begin(), p.end());
	in.insert(in.end(), c.begin(), c.end());
	std::vector<unsigned char> payload;
	DecodeResult r = Decode(in.data(), in.size() - 10, &payload);
	CHECK(!r.error && !r.close);
	CHECK(std::string(payload.begin(), payload.end()) == "abcd");
	CHECK(r.consumed == a.size() + b.size() + p.size());
	CHECK(r.control.size() == 4 && r.control[0] == 0x8a && r.control[1] == 2 && r.control[2] == 'h');
	r = Decode(in.data() + r.consumed, in.size() - r.consumed, &payload);
	CHECK(r.consumed == c.size() && payload.size() == 304);

	auto cl = Masked(OP_CLOSE, "");
	r = Decode(cl.data(), cl.size(), &payload);
	CHECK(r.close && r.control.size() == 2 && r.control[0] == 0x88);

	std::vector<unsigned char> unmasked = { 0x82, 0x01, 'x' };
	CHECK(Decode(unmasked.data(), unmasked.size(), &payload).error);

	unsigned char h[10];
	CHECK(FrameHeader(5, OP_BINARY, h) == 2 && h[0] == 0x82 && h[1] == 5);
	CHECK(FrameHeader(300, OP_BINARY, h) == 4 && h[1] == 126 && h[2] == 1 && h[3] == 44);
	CHECK(FrameHeader(70000, OP_BINARY, h) == 10 && h[1] == 127 && h[7] == 1 && h[8] == 0x11 && h[9] == 0x70);

	if (failures) return 1;
	std::printf("websocket_test: all checks passed\n");
	return 0;
}
