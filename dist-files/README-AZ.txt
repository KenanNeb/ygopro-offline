YGOPro Offline (TDOANE kartlari ile)
====================================

1. Kart sekilleri: kohne TDOANE oyununun "YGOPRO\pics" qovlugunu
   bu qovluqdaki "pics" qovluguna kopyala. Sekilsiz de oynamaq olar.
2. YGOPro.exe-ni ac.

Host olmaq (oz komputerinde server):
  LAN Mode -> Host -> ayarlari sec -> OK.
  Dostun sene qosulmaq ucun senin IP unvanini bilmelidir.
  Internetden oynamaq ucun modemde 7911 TCP portunu ac
  ve ya Radmin VPN / ZeroTier istifade et.
  Windows Firewall sual verse "Allow" bas.

Qosulmaq:
  LAN Mode -> Host IP yerine hostun IP-sini, Port yerine 7911 yaz -> Join.
  Eyni sebekedeki oyunlar siyahida avtomatik gorunur (Refresh).

Oz server siyahin:
  Oz saytinda (meselen http://saytin.az/servers.txt) metn fayli saxla,
  her setirde bir server:  Ad|IP ve ya domen|port
    Menim serverim|203.0.113.5|7911
    Dostun serveri|oyun.example.com|7922
  # ile baslayan setirler serh sayilir.
  Settings -> "Server list URL" yerine bu unvani yaz.
  LAN Mode -> "Download server list" bas, sonra soldaki siyahidan
  serveri sec (IP ve port ozu dolur) -> Join.
  Son yuklenen siyahi serverlist.txt faylinda qalir, internetsiz de gorunur.

Sahe fonu:
  Settings -> "Field background":
    Stadium - sahe arxa fon sekilindedir (evvelki kimi)
    Transparent / darker / lighter - sahenin ustune seffaf xalca cekilir.

Ayrica server (oynamadan host etmek):
  YGOPro_Server.exe-ni bu qovluqda ac (pencere acilmir, konsol).
  Otaq avtomatik acilir; oyuncular "Join" ile IP:7911-e qosulur.
  Birinci qosulan otagin sahibidir (duel-i o baslayir).
  Otaq baglananda yenisi acilir. Dayandirmaq: Ctrl+C.
  Ayarlar: YGOPro_Server.exe --port 7911 --mode single|match|tag
           --lp 8000 --time 180 --password gizli --name Otaq
           --cards all|ocg|tcg --lflist 0 --no-check-deck
  Port mesguldursa (meselen oyunda host acigdir) server
  "Port ... is already in use" yazir ve baglanir.

Mənbə kodu: GPL v2.0. Orijinal: github.com/Fluorohydride/ygopro

Personaj (Kai Valen / Nyra Vex):
  Duel otaginda deste siyahisinin yaninda personaji sec.
  Duel zamani personajin sahenin yaninda dayanir, hucum edende hereket edir.
  Reqibin secdiyi personaj yuxari sagda gorunur.

Hekaye rejimi (Story):
  Esas menyu -> Story (Hekaye). "Odlar Kubokunun yolu": 6 fesil,
  her fesilde komputer reqibi ile bir duel, asandan cetine dogru.
  Fesli sec -> Duele basla -> otaqda oz desteni sec -> Ready -> Start.
  Her ilk qelebe novbeti fesli acir ve mukafat verir: reqibin destesi
  (deste siyahisinda "Story" qovlugu), gumus ve qizil postament
  (Companion), alov duel diski (Character). Irelileyis system.conf-da
  "story_progress" setrinde saxlanir (0 = yeniden basla).
