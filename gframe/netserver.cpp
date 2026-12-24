#include "config.h"
#include "netserver.h"
#include "single_duel.h"
#include "tag_duel.h"
#include "deck_manager.h"
#include "ai_player.h"
#include "mysocket.h"
#include "websocket.h"
#include <thread>
#include <atomic>
#include <random>
#include <set>
#include <unordered_map>
#include <unordered_set>
#include <vector>
#include <event2/event.h>
#include <event2/listener.h>
#include <event2/bufferevent.h>
#include <event2/buffer.h>

namespace ygo {

namespace{
	std::unordered_map<bufferevent*, DuelPlayer> users{};
	unsigned short server_port{};
	event_base* net_evbase{};
	event* broadcast_ev{};
	event* duel_etimer{};
	evconnlistener* listener{};
	DuelMode* duel_mode{};
	bool broadcast_enabled{};
	std::atomic<bool> server_running{ false };
	std::set<bufferevent*> closing_bevs{};

	// Browser players connect with WebSocket on the same port (see websocket.h). raw holds bytes
	// not yet read as frames (or as the HTTP request before the upgrade), stream the unwrapped
	// packet bytes not yet read as packets.
	struct WsConnection {
		bool open = false;
		std::vector<unsigned char> raw;
		std::vector<unsigned char> stream;
	};
	std::unordered_map<bufferevent*, WsConnection> ws_conns{};
	std::unordered_set<bufferevent*> plain_conns{};

	void ForgetConnection(bufferevent* bev) {
		ws_conns.erase(bev);
		plain_conns.erase(bev);
	}

	// built-in computer opponent for the next rooms
	struct AIConfig {
		bool enabled{ false };
		int level{ AI_LEVEL_MEDIUM };
		std::vector<uint32_t> deck;
		uint32_t mainc{};
		wchar_t name[20]{};
	} ai_config;
	AIPlayer* ai_player{};

	// see SetDuelSeed
	struct DuelSeed {
		bool fixed{ false };
		std::mt19937 rng;
	} duel_seed;

	// seats the computer opponent once the room has its first human player
	void AddAIPlayer() {
		if(!ai_config.enabled || ai_player || !duel_mode || duel_mode->host_info.mode == MODE_TAG)
			return;
		ai_player = new AIPlayer(net_evbase, ai_config.level, ai_config.deck, ai_config.mainc, ai_config.name);
		ai_player->Join(duel_mode->pass);
	}

	void FinishClosing(bufferevent* bev) {
		ForgetConnection(bev);
		closing_bevs.erase(bev);
		bufferevent_free(bev);
	}
	void CloseAfterWrite(bufferevent* bev, void*) {
		if(evbuffer_get_length(bufferevent_get_output(bev)) == 0)
			FinishClosing(bev);
	}
	void CloseAfterWriteEvent(bufferevent* bev, short, void*) {
		FinishClosing(bev);
	}
	unsigned char net_server_read[SIZE_NETWORK_BUFFER]{};

	void DuelTimer(EventSocket, short, void* arg) {
		static_cast<DuelMode*>(arg)->TimerTick();
	}
}

unsigned char NetServer::net_server_write[SIZE_NETWORK_BUFFER]{};
size_t NetServer::last_sent{};
bufferevent* NetServer::disconnecting_bev = nullptr;

void NetServer::DeliverToAI(DuelPlayer* dp) {
	if(last_sent < 3)
		return;
	dp->ai->Receive(net_server_write[2], net_server_write + 3, last_sent - 3);
}
void NetServer::SetAIOpponent(int level, const std::vector<uint32_t>& deck, uint32_t mainc, const wchar_t* name) {
	ai_config.enabled = true;
	ai_config.level = (level < AI_LEVEL_EASY || level > AI_LEVEL_HARD) ? AI_LEVEL_MEDIUM : level;
	ai_config.deck = deck;
	ai_config.mainc = mainc;
	BufferIO::CopyWideString(name, ai_config.name);
}
void NetServer::ClearAIOpponent() {
	ai_config = AIConfig();
}
void NetServer::SetDuelSeed(uint32_t seed) {
	duel_seed.fixed = true;
	duel_seed.rng.seed(seed);
}
uint32_t NetServer::RandomSeed() {
	if(duel_seed.fixed)
		return (uint32_t)duel_seed.rng();
	thread_local std::random_device rd;
	return rd();
}
int NetServer::WriteBufferEvent(bufferevent* bufev, const void* data, size_t size) {
	auto it = ws_conns.find(bufev);
	if(it != ws_conns.end()) {
		if(!it->second.open)
			return -1;
		unsigned char head[10];
		size_t hlen = websocket::FrameHeader(size, websocket::OP_BINARY, head);
		if(bufferevent_write(bufev, head, hlen) != 0)
			return -1;
	}
	return bufferevent_write(bufev, data, size);
}

bool NetServer::BindServer(unsigned short port, unsigned int ip, unsigned short* out_actual_port, bool enable_broadcast) {
	if(net_evbase)
		return false;
	net_evbase = event_base_new();
	if(!net_evbase)
		return false;
	sockaddr_in sin;
	std::memset(&sin, 0, sizeof sin);
	sin.sin_family = AF_INET;
	sin.sin_addr.s_addr = htonl(ip);
	sin.sin_port = htons(port);
	listener = evconnlistener_new_bind(net_evbase, ServerAccept, nullptr,
	                                   LEV_OPT_CLOSE_ON_FREE | LEV_OPT_REUSEABLE, -1, (sockaddr*)&sin, sizeof(sin));
	if(!listener) {
		event_base_free(net_evbase);
		net_evbase = nullptr;
		return false;
	}
	sockaddr_in bound_addr;
	std::memset(&bound_addr, 0, sizeof bound_addr);
	socklen_t bound_addr_len = sizeof bound_addr;
	if(getsockname(evconnlistener_get_fd(listener), (sockaddr*)&bound_addr, &bound_addr_len) == SOCKET_RESULT_ERROR) {
		evconnlistener_free(listener);
		listener = nullptr;
		event_base_free(net_evbase);
		net_evbase = nullptr;
		return false;
	}
	server_port = ntohs(bound_addr.sin_port);
	if(out_actual_port)
		*out_actual_port = server_port;
	broadcast_enabled = enable_broadcast;
	evconnlistener_set_error_cb(listener, ServerAcceptError);
	return true;
}
bool NetServer::StartServer(unsigned short port, unsigned int ip, unsigned short* out_actual_port, bool enable_broadcast) {
	if(!BindServer(port, ip, out_actual_port, enable_broadcast))
		return false;
	server_running = true;
	std::thread(ServerThread).detach();
	return true;
}
bool NetServer::StartDedicated(unsigned short port, const HostInfo& info, const wchar_t* name, const wchar_t* pass) {
	if(!BindServer(port, 0, nullptr, true))
		return false;
	HostInfo room = info;
	if(!CreateDuelMode(room)) {
		evconnlistener_free(listener);
		listener = nullptr;
		event_base_free(net_evbase);
		net_evbase = nullptr;
		return false;
	}
	BufferIO::CopyWideString(name, duel_mode->name);
	BufferIO::CopyWideString(pass, duel_mode->pass);
	StartBroadcast();
	server_running = true;
	std::thread(ServerThread).detach();
	return true;
}
bool NetServer::IsRunning() {
	return server_running;
}
bool NetServer::CreateDuelMode(HostInfo& info) {
	// card pool: 0-5 as upstream, RULE_RUSH for Rush Duel; anything else means all cards (5)
	if(info.rule > RULE_RUSH)
		info.rule = 5;
	if(info.mode > MODE_TAG)
		info.mode = MODE_SINGLE;
	bool found = false;
	for (const auto& lflist : deckManager._lfList) {
		if(info.lflist == lflist.hash) {
			found = true;
			break;
		}
	}
	if (!found) {
		if (deckManager._lfList.size())
			info.lflist = deckManager._lfList[0].hash;
		else
			info.lflist = 0;
	}
	if (info.mode == MODE_SINGLE)
		duel_mode = new SingleDuel(false);
	else if (info.mode == MODE_MATCH)
		duel_mode = new SingleDuel(true);
	else if (info.mode == MODE_TAG)
		duel_mode = new TagDuel();
	else
		return false;
	duel_etimer = event_new(net_evbase, -1, EV_PERSIST, DuelTimer, duel_mode);
	duel_mode->host_info = info;
	return true;
}
bool NetServer::StartBroadcast() {
	if(!net_evbase || !broadcast_enabled)
		return false;
	Socket udp = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
	int opt = 1;
	setsockopt(udp, SOL_SOCKET, SO_BROADCAST, (const char*)&opt, sizeof opt);
	setsockopt(udp, SOL_SOCKET, SO_REUSEADDR, (const char*)&opt, sizeof opt);
	sockaddr_in addr;
	std::memset(&addr, 0, sizeof addr);
	addr.sin_family = AF_INET;
	addr.sin_port = htons(7920);
	addr.sin_addr.s_addr = 0;
	if(bind(udp, (sockaddr*)&addr, sizeof(addr)) == SOCKET_RESULT_ERROR) {
		CloseSocket(udp);
		return false;
	}
	broadcast_ev = event_new(net_evbase, udp, EV_READ | EV_PERSIST, BroadcastEvent, nullptr);
	event_add(broadcast_ev, nullptr);
	return true;
}
void NetServer::StopServer() {
	if(!net_evbase)
		return;
	if(duel_mode)
		duel_mode->EndDuel();
	event_base_loopexit(net_evbase, 0);
}
void NetServer::StopBroadcast() {
	if(!net_evbase || !broadcast_ev)
		return;
	event_del(broadcast_ev);
	EventSocket fd;
	event_get_assignment(broadcast_ev, 0, &fd, 0, 0, 0);
	evutil_closesocket(fd);
	event_free(broadcast_ev);
	broadcast_ev = nullptr;
}
void NetServer::StopListen() {
	evconnlistener_disable(listener);
	StopBroadcast();
}
void NetServer::StartDuelTimer() {
	if(!duel_etimer)
		return;
	timeval timeout = { 1, 0 };
	event_add(duel_etimer, &timeout);
}
void NetServer::StopDuelTimer() {
	if(duel_etimer)
		event_del(duel_etimer);
}
void NetServer::BroadcastEvent(EventSocket fd, short events, void* arg) {
	sockaddr_in bc_addr;
	socklen_t sz = sizeof(sockaddr_in);
	char buf[256];
	int ret = recvfrom(fd, buf, 256, 0, (sockaddr*)&bc_addr, &sz);
	if(ret == -1)
		return;
	HostRequest packet;
	std::memcpy(&packet, buf, sizeof packet);
	const HostRequest* pHR = &packet;
	if(pHR->identifier == NETWORK_CLIENT_ID) {
		sockaddr_in sockTo;
		sockTo.sin_addr.s_addr = bc_addr.sin_addr.s_addr;
		sockTo.sin_family = AF_INET;
		sockTo.sin_port = htons(7921);
		HostPacket hp;
		hp.identifier = NETWORK_SERVER_ID;
		hp.port = server_port;
		hp.version = PRO_VERSION;
		hp.host = duel_mode->host_info;
		BufferIO::CopyCharArray(duel_mode->name, hp.name);
		sendto(fd, (const char*)&hp, sizeof(HostPacket), 0, (sockaddr*)&sockTo, sizeof(sockTo));
	}
}
void NetServer::ServerAccept(evconnlistener* listener, EventSocket fd, sockaddr* address, int socklen, void* ctx) {
	bufferevent* bev = bufferevent_socket_new(net_evbase, fd, BEV_OPT_CLOSE_ON_FREE);
	DuelPlayer dp;
	dp.name[0] = 0;
	dp.type = 0xff;
	dp.bev = bev;
	users[bev] = dp;
	bufferevent_setcb(bev, ServerEchoRead, nullptr, ServerEchoEvent, nullptr);
	bufferevent_enable(bev, EV_READ);
}
void NetServer::ServerAcceptError(evconnlistener* listener, void* ctx) {
	event_base_loopexit(net_evbase, 0);
}
/*
* packet_len: 2 bytes
* proto: 1 byte
* [data]: (packet_len - 1) bytes
*/
void NetServer::ServerEchoRead(bufferevent *bev, void *ctx) {
	evbuffer* input = bufferevent_get_input(bev);
	size_t len = evbuffer_get_length(input);
	if(!plain_conns.count(bev) && !ws_conns.count(bev)) {
		if(len < 4)
			return;
		unsigned char first[4];
		evbuffer_copyout(input, first, sizeof first);
		if(websocket::LooksLikeHandshake(first, sizeof first))
			ws_conns[bev];
		else
			plain_conns.insert(bev);
	}
	if(ws_conns.count(bev)) {
		WebSocketRead(bev);
		return;
	}
	if (len < 2)
		return;
	uint16_t packet_len = 0;
	while (len >= 2) {
		evbuffer_copyout(input, &packet_len, sizeof packet_len);
		if (len < packet_len + 2)
			break;
		int read_len = evbuffer_remove(input, net_server_read, packet_len + 2);
		if (read_len > 2)
			HandleCTOSPacket(&users[bev], &net_server_read[2], read_len - 2);
		len -= packet_len + 2;
	}
}
void NetServer::WebSocketRead(bufferevent* bev) {
	evbuffer* input = bufferevent_get_input(bev);
	WsConnection& conn = ws_conns[bev];
	size_t len = evbuffer_get_length(input);
	size_t old = conn.raw.size();
	conn.raw.resize(old + len);
	evbuffer_remove(input, conn.raw.data() + old, len);
	if(!conn.open) {
		size_t used = 0;
		std::string answer;
		auto result = websocket::Handshake(conn.raw.data(), conn.raw.size(), &used, &answer);
		if(result == websocket::HandshakeResult::NeedMore)
			return;
		bufferevent_write(bev, answer.data(), answer.size());
		if(result == websocket::HandshakeResult::Bad) {
			DisconnectPlayer(&users[bev]);
			return;
		}
		conn.open = true;
		conn.raw.erase(conn.raw.begin(), conn.raw.begin() + used);
	}
	auto decoded = websocket::Decode(conn.raw.data(), conn.raw.size(), &conn.stream);
	conn.raw.erase(conn.raw.begin(), conn.raw.begin() + decoded.consumed);
	if(!decoded.control.empty())
		bufferevent_write(bev, decoded.control.data(), decoded.control.size());
	// Whole packets: uint16 length, then that many bytes (type and data), as on plain TCP.
	size_t off = 0;
	while(conn.stream.size() - off >= 2) {
		uint16_t packet_len = conn.stream[off] | (conn.stream[off + 1] << 8);
		if(conn.stream.size() - off < (size_t)packet_len + 2)
			break;
		if(packet_len > 0) {
			std::memcpy(net_server_read, conn.stream.data() + off + 2, packet_len);
			HandleCTOSPacket(&users[bev], net_server_read, packet_len);
			// The packet may have closed this connection.
			if(!users.count(bev) || !ws_conns.count(bev))
				return;
		}
		off += packet_len + 2;
	}
	WsConnection& still = ws_conns[bev];
	still.stream.erase(still.stream.begin(), still.stream.begin() + off);
	if(decoded.error || decoded.close) {
		DuelPlayer* dp = &users[bev];
		auto* prev_disconnect = disconnecting_bev;
		if(decoded.error)
			disconnecting_bev = bev;
		if(dp->game)
			dp->game->LeaveGame(dp);
		else
			DisconnectPlayer(dp);
		disconnecting_bev = prev_disconnect;
	}
}
void NetServer::ServerEchoEvent(bufferevent* bev, short events, void* ctx) {
	if (events & (BEV_EVENT_EOF | BEV_EVENT_ERROR)) {
		DuelPlayer* dp = &users[bev];
		DuelMode* dm = dp->game;
		auto* prev_disconnect = disconnecting_bev;
		disconnecting_bev = bev;
		if(dm)
			dm->LeaveGame(dp);
		else
			DisconnectPlayer(dp);
		disconnecting_bev = prev_disconnect;
	}
}
void NetServer::ServerThread() {
	event_base_dispatch(net_evbase);
	for(auto bit = users.begin(); bit != users.end(); ++bit) {
		bufferevent_disable(bit->first, EV_READ);
		bufferevent_free(bit->first);
	}
	users.clear();
	ws_conns.clear();
	plain_conns.clear();
	for(auto* bev : closing_bevs)
		bufferevent_free(bev);
	closing_bevs.clear();
	evconnlistener_free(listener);
	listener = nullptr;
	if(broadcast_ev) {
		EventSocket fd;
		event_get_assignment(broadcast_ev, 0, &fd, 0, 0, 0);
		evutil_closesocket(fd);
		event_free(broadcast_ev);
		broadcast_ev = nullptr;
	}
	if(duel_etimer)
		event_free(duel_etimer);
	duel_etimer = nullptr;
	if(duel_mode)
		delete duel_mode;
	duel_mode = nullptr;
	delete ai_player;
	ai_player = nullptr;
	event_base_free(net_evbase);
	net_evbase = nullptr;
	server_running = false;
}
void NetServer::DisconnectPlayer(DuelPlayer* dp) {
	if(dp->ai) {
		if(dp->game)
			dp->game->OnPlayerDisconnected(dp);
		dp->ai->Detach();
		return;
	}
	auto bit = users.find(dp->bev);
	if(bit != users.end()) {
		if(dp->game) {
			dp->game->OnPlayerDisconnected(dp);
			dp->game = nullptr;
		}
		bufferevent* bev = dp->bev;
		bufferevent_disable(bev, EV_READ);
		users.erase(bit);
		// A WebSocket connection keeps its framing until the last packets are sent.
		if(ws_conns.count(bev) && evbuffer_get_length(bufferevent_get_output(bev)) == 0)
			ForgetConnection(bev);
		plain_conns.erase(bev);
		// bufferevent_flush does nothing on socket bufferevents, so freeing right away drops
		// packets that are still queued (e.g. the version or join error the player should see).
		// Close only after the output buffer has been sent, or after a short timeout.
		if(evbuffer_get_length(bufferevent_get_output(bev)) > 0) {
			closing_bevs.insert(bev);
			bufferevent_setcb(bev, nullptr, CloseAfterWrite, CloseAfterWriteEvent, nullptr);
			timeval timeout = { 3, 0 };
			bufferevent_set_timeouts(bev, nullptr, &timeout);
			bufferevent_enable(bev, EV_WRITE);
		} else {
			bufferevent_free(bev);
		}
	}
}
void NetServer::HandleCTOSPacket(DuelPlayer* dp, unsigned char* data, size_t len) {
	auto pdata = data;
	unsigned char pktType = BufferIO::Read<uint8_t>(pdata);
	if((pktType != CTOS_SURRENDER) && (pktType != CTOS_CHAT) && (dp->state == 0xff || (dp->state && dp->state != pktType)))
		return;
	switch(pktType) {
	case CTOS_RESPONSE: {
		if(!dp->game || !duel_mode->pduel)
			return;
		if (len < 1 + sizeof(unsigned char))
			return;
		duel_mode->GetResponse(dp, pdata, len - 1);
		break;
	}
	case CTOS_TIME_CONFIRM: {
		if(!dp->game || !duel_mode->pduel)
			return;
		duel_mode->TimeConfirm(dp);
		break;
	}
	case CTOS_CHAT: {
		if(!dp->game)
			return;
		if (len < 1 + sizeof(uint16_t) * 1)
			return;
		if (len > 1 + sizeof(uint16_t) * LEN_CHAT_MSG)
			return;
		if ((len - 1) % sizeof(uint16_t))
			return;
		duel_mode->Chat(dp, pdata, len - 1);
		break;
	}
	case CTOS_UPDATE_DECK: {
		if(!dp->game)
			return;
		if (len < 1 + sizeof(uint32_t) * 2)
			return;
		duel_mode->UpdateDeck(dp, pdata, len - 1);
		break;
	}
	case CTOS_HAND_RESULT: {
		if(!dp->game)
			return;
		if (len < 1 + sizeof(CTOS_HandResult))
			return;
		CTOS_HandResult packet;
		std::memcpy(&packet, pdata, sizeof packet);
		const auto* pkt = &packet;
		dp->game->HandResult(dp, pkt->res);
		break;
	}
	case CTOS_TP_RESULT: {
		if(!dp->game)
			return;
		if (len < 1 + sizeof(CTOS_TPResult))
			return;
		CTOS_TPResult packet;
		std::memcpy(&packet, pdata, sizeof packet);
		const auto* pkt = &packet;
		dp->game->TPResult(dp, pkt->res);
		break;
	}
	case CTOS_PLAYER_INFO: {
		if (len < 1 + sizeof(CTOS_PlayerInfo))
			return;
		CTOS_PlayerInfo packet;
		std::memcpy(&packet, pdata, sizeof packet);
		auto pkt = &packet;
		BufferIO::NullTerminate(pkt->name);
		BufferIO::CopyCharArray(pkt->name, dp->name);
		break;
	}
	case CTOS_EXTERNAL_ADDRESS: {
		// for other server & reverse proxy use only
		/*
		wchar_t hostname[LEN_HOSTNAME];
		uint32_t real_ip = ntohl(BufferIO::Read<int32_t>(pdata));
		BufferIO::CopyCharArray((uint16_t*)pdata, hostname);
		*/
		break;
	}
	case CTOS_CREATE_GAME: {
		if(dp->game || duel_mode)
			return;
		if (len < 1 + sizeof(CTOS_CreateGame))
			return;
		CTOS_CreateGame packet;
		std::memcpy(&packet, pdata, sizeof packet);
		auto pkt = &packet;
		if(!CreateDuelMode(pkt->info))
			return;
		BufferIO::NullTerminate(pkt->name);
		BufferIO::NullTerminate(pkt->pass);
		BufferIO::CopyCharArray(pkt->name, duel_mode->name);
		BufferIO::CopyCharArray(pkt->pass, duel_mode->pass);
		duel_mode->JoinGame(dp, 0, true);
		StartBroadcast();
		AddAIPlayer();
		break;
	}
	case CTOS_JOIN_GAME: {
		if (!duel_mode)
			return;
		if (len < 1 + sizeof(CTOS_JoinGame))
			return;
		duel_mode->JoinGame(dp, pdata, false);
		if(dp->game && !dp->ai)
			AddAIPlayer();
		break;
	}
	case CTOS_LEAVE_GAME: {
		if (!duel_mode)
			return;
		duel_mode->LeaveGame(dp);
		break;
	}
	case CTOS_SURRENDER: {
		if (!duel_mode)
			return;
		duel_mode->Surrender(dp);
		break;
	}
	case CTOS_HS_TODUELIST: {
		if (!duel_mode || duel_mode->pduel)
			return;
		duel_mode->ToDuelist(dp);
		break;
	}
	case CTOS_HS_TOOBSERVER: {
		if (!duel_mode || duel_mode->pduel)
			return;
		duel_mode->ToObserver(dp);
		break;
	}
	case CTOS_HS_READY:
	case CTOS_HS_NOTREADY: {
		if (!duel_mode || duel_mode->pduel)
			return;
		duel_mode->PlayerReady(dp, (CTOS_HS_NOTREADY - pktType) != 0);
		break;
	}
	case CTOS_HS_KICK: {
		if (!duel_mode || duel_mode->pduel)
			return;
		if (len < 1 + sizeof(CTOS_Kick))
			return;
		CTOS_Kick packet;
		std::memcpy(&packet, pdata, sizeof packet);
		const auto* pkt = &packet;
		duel_mode->PlayerKick(dp, pkt->pos);
		break;
	}
	case CTOS_CHARACTER: {
		if(!dp->game || len < 1 + sizeof(uint8_t))
			return;
		uint8_t id = BufferIO::Read<uint8_t>(pdata);
		uint16_t border = 0;
		if(len >= 1 + sizeof(uint8_t) + sizeof(uint16_t))
			border = BufferIO::Read<uint16_t>(pdata);
		uint32_t avatar = AVATAR_NONE;
		if(len >= 1 + sizeof(uint8_t) + sizeof(uint16_t) + sizeof(uint32_t))
			avatar = BufferIO::Read<uint32_t>(pdata);
		STOC_Character info;
		info.id = id;
		info.border = border;
		info.avatar = avatar;
		if(len >= 1 + sizeof(uint8_t) + sizeof(uint16_t) + sizeof(uint32_t) + sizeof(uint32_t) + sizeof(uint8_t)) {
			info.companion = BufferIO::Read<uint32_t>(pdata);
			info.companion_style = BufferIO::Read<uint8_t>(pdata);
		}
		dp->game->SetCharacter(dp, info);
		break;
	}
	case CTOS_HS_START: {
		if (!duel_mode || duel_mode->pduel)
			return;
		duel_mode->StartDuel(dp);
		break;
	}
	}
}
size_t NetServer::CreateChatPacket(unsigned char* src, int src_size, unsigned char* dst, uint16_t dst_player_type) {
	uint16_t src_msg[LEN_CHAT_MSG];
	std::memcpy(src_msg, src, src_size);
	const int src_len = src_size / sizeof(uint16_t);
	if (src_msg[src_len - 1] != 0)
		return 0;
	// STOC_Chat packet
	auto pdst = dst;
	BufferIO::Write<uint16_t>(pdst, dst_player_type);
	std::memcpy(pdst, src_msg, src_size);
	pdst += src_size;
	return sizeof(dst_player_type) + src_size;
}

}
