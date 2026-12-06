#ifndef YGOPRO_LOCAL_IP_H
#define YGOPRO_LOCAL_IP_H

#include <string>
#include <vector>

namespace ygo {

// IPv4 addresses of this computer's active network adapters, loopback excluded.
// Shown to the host so they can tell the other players where to connect.
std::vector<std::wstring> GetLocalIPv4Addresses();

}

#endif // YGOPRO_LOCAL_IP_H
