#include "local_ip.h"
#include <cstdio>

#ifdef _WIN32
#include <winsock2.h>
#include <ws2tcpip.h>
#include <iphlpapi.h>
#else
#include <arpa/inet.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <netinet/in.h>
#endif

namespace ygo {

namespace {

void AddAddress(std::vector<std::wstring>& out, unsigned int addr_host_order) {
	if ((addr_host_order >> 24) == 127 || addr_host_order == 0)
		return;
	if ((addr_host_order >> 16) == 0xa9fe) // 169.254.x.x: no DHCP answer, not reachable
		return;
	wchar_t buf[16];
	std::swprintf(buf, 16, L"%u.%u.%u.%u", addr_host_order >> 24, (addr_host_order >> 16) & 0xff,
	              (addr_host_order >> 8) & 0xff, addr_host_order & 0xff);
	for (const auto& s : out)
		if (s == buf)
			return;
	out.emplace_back(buf);
}

}

std::vector<std::wstring> GetLocalIPv4Addresses() {
	std::vector<std::wstring> result;
#ifdef _WIN32
	ULONG size = 15000;
	std::vector<unsigned char> buffer(size);
	ULONG flags = GAA_FLAG_SKIP_ANYCAST | GAA_FLAG_SKIP_MULTICAST | GAA_FLAG_SKIP_DNS_SERVER;
	ULONG ret = GetAdaptersAddresses(AF_INET, flags, nullptr, reinterpret_cast<IP_ADAPTER_ADDRESSES*>(buffer.data()), &size);
	if (ret == ERROR_BUFFER_OVERFLOW) {
		buffer.resize(size);
		ret = GetAdaptersAddresses(AF_INET, flags, nullptr, reinterpret_cast<IP_ADAPTER_ADDRESSES*>(buffer.data()), &size);
	}
	if (ret != NO_ERROR)
		return result;
	for (auto* adapter = reinterpret_cast<IP_ADAPTER_ADDRESSES*>(buffer.data()); adapter; adapter = adapter->Next) {
		if (adapter->OperStatus != IfOperStatusUp || adapter->IfType == IF_TYPE_SOFTWARE_LOOPBACK)
			continue;
		for (auto* ua = adapter->FirstUnicastAddress; ua; ua = ua->Next) {
			if (ua->Address.lpSockaddr->sa_family != AF_INET)
				continue;
			auto* sin = reinterpret_cast<sockaddr_in*>(ua->Address.lpSockaddr);
			AddAddress(result, ntohl(sin->sin_addr.s_addr));
		}
	}
#else
	ifaddrs* list = nullptr;
	if (getifaddrs(&list) != 0)
		return result;
	for (ifaddrs* it = list; it; it = it->ifa_next) {
		if (!it->ifa_addr || it->ifa_addr->sa_family != AF_INET)
			continue;
		if (!(it->ifa_flags & IFF_UP) || (it->ifa_flags & IFF_LOOPBACK))
			continue;
		auto* sin = reinterpret_cast<sockaddr_in*>(it->ifa_addr);
		AddAddress(result, ntohl(sin->sin_addr.s_addr));
	}
	freeifaddrs(list);
#endif
	return result;
}

}
