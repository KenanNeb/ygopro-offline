#ifndef YGO_WEBSOCKET_H
#define YGO_WEBSOCKET_H

// Just enough of WebSocket (RFC 6455) for browsers to speak the normal YGOPro packet protocol:
// the server answers the HTTP upgrade, unwraps the binary frames the browser sends into the
// usual byte stream, and wraps each packet it sends in one binary frame. Plain TCP clients on the
// same port are untouched: a connection is a WebSocket one only if its first bytes are "GET ".

#include <cstddef>
#include <cstdint>
#include <string>
#include <vector>

namespace ygo {
namespace websocket {

// True when these first bytes of a connection start an HTTP request.
bool LooksLikeHandshake(const unsigned char* data, size_t len);

// The Sec-WebSocket-Accept value for a client's Sec-WebSocket-Key.
std::string AcceptKey(const std::string& key);

enum class HandshakeResult { NeedMore, Ok, Bad };
// Reads the HTTP upgrade request at the start of data. On Ok, consumed is the request's length
// and response is the 101 answer to send; on Bad, response is a 400 answer.
HandshakeResult Handshake(const unsigned char* data, size_t len, size_t* consumed, std::string* response);

struct DecodeResult {
	size_t consumed = 0;      // bytes of whole frames read from the input
	bool close = false;       // the client sent a close frame
	bool error = false;       // a broken or unmasked frame, or one too large: drop the client
	std::vector<unsigned char> control; // frames to send back (pong for ping, close for close)
};
// Reads all whole frames in data; the payload of data frames is appended to payload.
DecodeResult Decode(const unsigned char* data, size_t len, std::vector<unsigned char>* payload, size_t max_frame = 1 << 20);

// The header of an unmasked server frame carrying len bytes. Returns the header length (2 to 10).
size_t FrameHeader(size_t len, unsigned char opcode, unsigned char* out);

constexpr unsigned char OP_CONTINUATION = 0x0;
constexpr unsigned char OP_TEXT = 0x1;
constexpr unsigned char OP_BINARY = 0x2;
constexpr unsigned char OP_CLOSE = 0x8;
constexpr unsigned char OP_PING = 0x9;
constexpr unsigned char OP_PONG = 0xa;

}
}

#endif
