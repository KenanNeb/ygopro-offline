"""Minimal YGOPro network client for protocol tests.

Packet format (gframe/network.h): uint16 length (type byte + data), uint8 type, data.
Strings are UTF-16LE, fixed 20 units for names and passwords.
"""
import socket
import struct
import time

CTOS_UPDATE_DECK = 0x2
CTOS_HAND_RESULT = 0x3
CTOS_PLAYER_INFO = 0x10
CTOS_CREATE_GAME = 0x11
CTOS_JOIN_GAME = 0x12
CTOS_LEAVE_GAME = 0x13
CTOS_HS_TODUELIST = 0x20
CTOS_HS_READY = 0x22
CTOS_HS_START = 0x25
CTOS_CHARACTER = 0x31  # uint8 character id (0 none, 1 Kai Valen, 2 Nyra Vex, 3 own avatar), optional uint16 frame, optional uint32 avatar

STOC_ERROR_MSG = 0x2
STOC_SELECT_HAND = 0x3
STOC_JOIN_GAME = 0x12
STOC_TYPE_CHANGE = 0x13
STOC_DUEL_START = 0x15
STOC_HS_PLAYER_ENTER = 0x20
STOC_HS_PLAYER_CHANGE = 0x21
STOC_CHARACTER = 0x31  # uint8 pos, uint8 character id, uint16 frame, uint32 avatar

ERRMSG_JOINERROR = 0x1
ERRMSG_DECKERROR = 0x2
ERRMSG_VERERROR = 0x4
DECKERROR_UNKNOWNCARD = 0x4

PRO_VERSION = 0x1362


def utf16_fixed(text, units=20):
    data = text.encode("utf-16-le")[: units * 2]
    return data + b"\x00" * (units * 2 - len(data))


def utf16_read(data):
    s = data.decode("utf-16-le", errors="replace")
    return s.split("\x00", 1)[0]


class Packet:
    def __init__(self, ptype, data):
        self.type = ptype
        self.data = data

    def __repr__(self):
        return f"Packet(0x{self.type:02x}, {len(self.data)} bytes)"


class YgoClient:
    def __init__(self, host, port, timeout=5.0):
        self.sock = socket.create_connection((host, port), timeout=timeout)
        self.sock.settimeout(timeout)
        self.buf = b""
        self.received = []

    def close(self):
        try:
            self.sock.close()
        except OSError:
            pass

    def send(self, ptype, data=b""):
        self.sock.sendall(struct.pack("<HB", len(data) + 1, ptype) + data)

    def send_player_info(self, name):
        self.send(CTOS_PLAYER_INFO, utf16_fixed(name))

    def send_raw_name(self, raw_units):
        """Send exactly 20 UTF-16 units without forcing a terminator."""
        self.send(CTOS_PLAYER_INFO, raw_units)

    def join(self, version=PRO_VERSION, password=""):
        self.send(CTOS_JOIN_GAME, struct.pack("<HxxI", version, 0) + utf16_fixed(password))

    def update_deck(self, main, side=()):
        body = struct.pack("<II", len(main), len(side))
        body += b"".join(struct.pack("<I", c) for c in list(main) + list(side))
        self.send(CTOS_UPDATE_DECK, body)

    def _read_packet(self, deadline):
        while True:
            if len(self.buf) >= 2:
                (length,) = struct.unpack_from("<H", self.buf)
                if len(self.buf) >= 2 + length:
                    raw = self.buf[2 : 2 + length]
                    self.buf = self.buf[2 + length :]
                    return Packet(raw[0], raw[1:])
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                return None
            self.sock.settimeout(remaining)
            try:
                chunk = self.sock.recv(65536)
            except socket.timeout:
                return None
            if not chunk:
                raise ConnectionError("server closed the connection")
            self.buf += chunk

    def recv_until(self, ptype, timeout=5.0):
        """Return the first packet of ptype (packets before it are kept in self.received)."""
        deadline = time.monotonic() + timeout
        for p in self.received:
            if p.type == ptype:
                self.received.remove(p)
                return p
        while True:
            p = self._read_packet(deadline)
            if p is None:
                raise TimeoutError(f"no packet 0x{ptype:02x} within {timeout}s; got {self.received}")
            if p.type == ptype:
                return p
            self.received.append(p)


def parse_error(packet):
    msg, code = struct.unpack("<BxxxI", packet.data[:8])
    return msg, code


def parse_player_enter(packet):
    return utf16_read(packet.data[:40]), packet.data[40]
