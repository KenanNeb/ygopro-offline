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
