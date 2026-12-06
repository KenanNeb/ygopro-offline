# Öz oflayn YGOPRO + öz LAN hosting — İcra Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Kaiba-Corporation serverlərindən asılı olmayan, TDOANE kart datası ilə işləyən, öz kompüterindən host edilə bilən (listen server) və ayrıca pəncərəsiz serveri olan YGOPRO versiyası.

**Architecture:** Fluorohydride/ygopro (C++/Irrlicht) + ygopro-core alt-modulu baza götürülür; `script` alt-modulu TDOANE-nin skriptləri ilə əvəz edilir, TDOANE asset-ləri (cards.cdb, pics, skins, sound, strings) repo-ya əlavə olunur. Host artıq oyundakı `NetServer` ilə işləyir; menyu sadələşdirilir. Ayrıca server eyni `NetServer` + ocgcore ilə pəncərəsiz ikinci premake hədəfidir.

**Tech Stack:** C++17, premake5, Irrlicht (modifikasiyalı), Lua 5.4 (C++ kimi), libevent, SQLite, miniaudio; Python 3 (şəbəkə protokol testləri); GitHub Actions (Windows MSVC build).

**Spec:** `docs/2026-12-05-offline-lan-design.md`

## Global Constraints
- Heç bir kənar serverə (Kaiba-Corporation və ya digər) bağlantı yoxdur; default `lastip` boşdur / `127.0.0.1`.
- Default host portu: `7911`, `system.conf`-da `serverport` ilə dəyişdirilə bilər.
- TDOANE-nin bütün kart datası saxlanılır: `cards.cdb`, `script/` (13 808 fayl), `pics/`, `skins/`, `sound/`, `textures/`, `strings.conf`.
- Rəsmi Yu-Gi-Oh personaj asset-i əlavə edilmir.
- Lisenziya GPL v2.0 — `LICENSE` və mənbə linkləri saxlanılır.
- Windows `.exe` GitHub Actions-da yığılır; Linux build yalnız yoxlama üçündür.

## Review Focus
1. Guest səhv/əlçatmaz IP yazır → oyun donmur, "Unable to connect to host." (system 1400) göstərir. → Task 5 testi.
2. Host portu artıq məşğuldur (ikinci host, ya da server açıqdır) → aydın xəta mesajı, çökmə yox. → Task 4 testi.
3. Host və guest fərqli build-lərdir (PRO_VERSION fərqli) → guest rədd edilir, aydın mesajla. → Task 5 testi.
4. Nickname-də Azərbaycan hərfləri (ə, ş, ğ, ı) və 20 simvoldan uzun ad → düzgün göstərilir / kəsilir, protokol pozulmur. → Task 5 testi.
5. Guest-in destesində host-un DB-də olmayan kart (fan kart) → host deck-i rədd edir, guest səbəbi görür. → Task 5 testi.

---

### Task 1: Repo bazası + TDOANE datası + Windows CI

**Files:**
- Create: repo kökü = `Fluorohydride/ygopro` tarixi ilə (upstream remote `upstream`), `ocgcore` alt-modulu saxlanılır
- Modify: `.gitmodules` — `script` alt-modulu silinir
- Create: `script/` (TDOANE skriptləri), `cards.cdb`, `pics/`, `skins/`, `sound/`, `textures/`, `fonts/`, `deck/`, `lflist.conf`, `strings.conf` (TDOANE-dən, mənbə: setup-dan çıxarılmış `game/app/YGOPRO/`)
- Modify: `.github/workflows/build.yml` — Windows x86 hədəfi saxlanılır, artefakt paketinə TDOANE datası daxil edilir; Linux/macOS işləri saxlanılır, release addımları silinir
- Create: `.gitattributes` — `pics/**`, `*.cdb`, `sound/**` Git LFS
- Create: `README.md` (Azərbaycanca: necə host olmaq, qoşulmaq, port açmaq)

**Interfaces:**
- Produces: `ygopro` binary-si repo kökündən işləyir (`./ygopro`, `YGOPro.exe`); `system.conf` kökdədir.

- [ ] Step 1: Repo-nu yarat, upstream-i itələ, `script` alt-modulunu TDOANE `script/` ilə əvəz et, asset-ləri LFS ilə əlavə et.
- [ ] Step 2: Yoxla: `git lfs ls-files | wc -l` > 0 və `ls script/c*.lua | wc -l` = `13805`+ (TDOANE sayı).
- [ ] Step 3: `build.yml`-də paketləmə addımı TDOANE fayllarını artefakta qoyur.
- [ ] Step 4: Push et, Actions-da Windows job-u yaşıl olur; artefakt zip-də `YGOPro.exe`, `cards.cdb`, `script/`, `pics/` var.
- [ ] Step 5: Commit `build: TDOANE data on upstream ygopro + Windows CI`.

### Task 2: Linux build + bütün skriptlərin core ilə uyğunluq testi

TDOANE skriptləri köhnə ola bilər; ən böyük risk budur.

**Files:**
- Create: `tools/script_check/script_check.cpp` — ocgcore-u link edir, `cards.cdb`-dən hər kartı `query_card`/`load_script` ilə yükləyir
- Create: `tools/script_check/premake5.lua` (və ya kök `premake5.lua`-da `script_check` hədəfi)
- Create: `tools/script_check/known_failures.txt`

**Interfaces:**
- Produces: `bin/release/script_check <cards.cdb> <script_dir>` → stdout-a hər səhv kart üçün `FAIL <code> <lua xətası>`, sonda `TOTAL <n> FAIL <m>`; exit code `m>0 ? 1 : 0`.

- [ ] Step 1: Linux-da `premake5 gmake && make -j` ilə `ygopro` yığılır (apt paketləri + Irrlicht mənbədən, CI-dəki kimi).
- [ ] Step 2: `script_check` yaz; hər kart üçün yeni duel yaradıb `create_card`/initial_effect çağırır, Lua xətalarını tutur.
- [ ] Step 3: İşlət: `./bin/release/script_check cards.cdb script/` — nəticəni qeyd et.
- [ ] Step 4: Xəta sayı çoxdursa (>1%): `ocgcore` alt-modulunu TDOANE skriptlərinin tarixinə uyğun commit-ə keçir (bisect: xəta sayını minimuma endirən commit), ya da `utility.lua`/`procedure.lua`-ya uyğunluq funksiyaları əlavə et. Qalan xətaları `known_failures.txt`-ə yaz.
- [ ] Step 5: Gözlənən: `FAIL` sayı = `known_failures.txt` sətir sayı, CI-də addım kimi işləyir.
- [ ] Step 6: Commit `test: card script compatibility check`.

### Task 3: Oflayn default-lar

**Files:**
- Modify: `system.conf` (repo-dakı default) — `lastip = 127.0.0.1`, `lastport = 7911`, `serverport = 7911`, `nickname = Player`, `roompass` silinir
- Modify: `gframe/game.cpp` (konfiq oxuma, ~1460-1470) — `serverport` yoxdursa 7911

- [ ] Step 1: Test: `grep -rnE "158\.69|kaiba|tdoane" system.conf gframe/ strings.conf` boş çıxır.
- [ ] Step 2: Default-ları dəyiş; build; oyun açılanda LAN pəncərəsində IP `127.0.0.1`, port `7911`.
- [ ] Step 3: Commit `feat: offline defaults`.

### Task 4: Sadə Host / Join menyusu

**Files:**
- Modify: `gframe/game.cpp` — əsas menyuda `LAN Mode` yerinə iki düymə: `Host Game` (yeni `BUTTON_QUICK_HOST`) və `Join Game` (`BUTTON_LAN_MODE`-u açır); host otağında öz IP-lərin göstərildiyi `stHostIPs` mətni
- Modify: `gframe/menu_handler.cpp` — `BUTTON_QUICK_HOST`: host ayarları pəncərəsini açır (mövcud `BUTTON_CREATE_HOST` axını); host başlayanda `NetServer::StartServer(port)` false qaytarırsa → `system 1411`-ə yeni mətn "Port %d is already in use." göstərilir
- Create: `gframe/local_ip.h/.cpp` — `std::vector<std::wstring> GetLocalIPv4Addresses()` (Windows: `GetAdaptersAddresses`, Linux: `getifaddrs`), loopback xaric
- Modify: `strings.conf` — `!system 1265 Host Game`, `!system 1266 Join Game`, `!system 1267 Your IP: %ls   Port: %d`, `!system 1268 Port %d is already in use.` (1260–1264 artıq "Master Rules" üçün istifadə olunur)

**Interfaces:**
- Produces: `GetLocalIPv4Addresses()`; `NetServer::StartServer` qaytarma dəyəri yoxlanılır.

- [ ] Step 1: Test (Linux, Xvfb): `tools/tests/test_port_in_use.sh` — 7911-də `nc -l` aç, `ygopro -c` işlət, oyun çökmür və logda/ekranda port xətası görünür (exit 0, proses canlıdır 5 san).
- [ ] Step 2: `GetLocalIPv4Addresses` + menyu dəyişiklikləri; build.
- [ ] Step 3: Testi işlət → PASS. Ekran görüntüsü: əsas menyu və host otağı (IP görünür).
- [ ] Step 4: Commit `feat: simple Host/Join menu with local IP display`.

### Task 5: Host ↔ Guest şəbəkə testləri (Python protokol klienti)

**Files:**
- Create: `tools/tests/ygo_client.py` — minimal CTOS/STOC klient: `connect(host, port)`, `send_player_info(name)`, `join(version, password)`, `recv_until(stoc_type, timeout)`; paket formatı `gframe/network.h`-dan
- Create: `tools/tests/test_lan.py` (pytest)

**Interfaces:**
- Consumes: `ygopro -c` (host yaradır, Xvfb altında) və ya Task 6-nın `ygopro_server`.
- Produces: `ygo_client.py` Task 6-da da istifadə olunur.

- [ ] Step 1: Testlər yaz:
  - `test_guest_joins_host`: host-a qoşul → `STOC_JOIN_GAME` alınır, `STOC_HS_PLAYER_ENTER` adı ilə.
  - `test_unreachable_host`: `ygopro -j` `-h 10.255.255.1` ilə → 15 san ərzində "Unable to connect" vəziyyəti, proses canlı.
  - `test_version_mismatch`: `PRO_VERSION+1` ilə join → `STOC_ERROR_MSG` (`ERRMSG_VERERROR`).
  - `test_unicode_nickname`: ad `"Kənan Əliyev Şəkili Ğ"` (21 simvol) → host 20 simvolda kəsir, `HS_PLAYER_ENTER`-də düzgün UTF-16.
  - `test_unknown_card_in_deck`: DB-də olmayan kod `999999999` ilə deck → `STOC_ERROR_MSG` (`ERRMSG_DECKERROR`).
- [ ] Step 2: İşlət, uğursuzluqları gör (mövcud davranışda keçməyənlər bug-dır → düzəlt).
- [ ] Step 3: `pytest tools/tests/test_lan.py -v` → hamısı PASS.
- [ ] Step 4: Əl testi: iki ygopro nüsxəsi (host + join) bir duel-i sona qədər oynayır, replay yazılır.
- [ ] Step 5: Commit `test: LAN host/guest protocol tests`.

### Task 6: Pəncərəsiz server (`ygopro_server`)

**Files:**
- Create: `gframe/server_main.cpp` — `main(argc, argv)`: `--port 7911`, `--mode single|match|tag`, `--lflist N`, `--lp 8000`, `--time 180`, `--password ""`; `DataManager`-i `cards.cdb` ilə yükləyir, `NetServer::StartServer` + oyun ayarları, konsola log (qoşulan oyunçular, duel başlanğıc/son), duel bitəndə yeni otaq açır
- Modify: `premake5.lua` / `gframe/premake5.lua` — `ygopro_server` hədəfi: `netserver.cpp`, `single_duel.cpp`, `tag_duel.cpp`, `data_manager.cpp`, `deck_manager.cpp`, `replay.cpp` + ocgcore; Irrlicht GUI-dən asılılıq yoxdur (lazım olan yerlərdə `#ifdef YGOPRO_SERVER_MODE`)
- Modify: `.github/workflows/build.yml` — `YGOPro_Server.exe` artefakta

**Interfaces:**
- Consumes: `ygo_client.py` (Task 5).
- Produces: `ygopro_server` binary-si.

- [ ] Step 1: Test: `tools/tests/test_server.py` — serveri işlət, iki `ygo_client` qoşulur, ikisi də `HS_TODUELIST` + `HS_READY` göndərir, host `HS_START` → hər iki klient `STOC_DUEL_START` alır; server prosesi pəncərəsiz və `DISPLAY` olmadan işləyir.
- [ ] Step 2: Testi işlət → FAIL (binary yoxdur).
- [ ] Step 3: `server_main.cpp` + premake hədəfi; build.
- [ ] Step 4: `pytest tools/tests/test_server.py -v` → PASS; port məşğul olanda exit code 2 + mesaj.
- [ ] Step 5: Windows CI artefaktında `YGOPro_Server.exe` var.
- [ ] Step 6: Commit `feat: headless dedicated server`.

### Task 7: TDOANE C++ fərqləri hesabatı

**Files:**
- Create: `docs/tdoane-differences.md`

- [ ] Step 1: TDOANE `strings.conf`, `system.conf` açarları, `YGOPRO.exe` sətirləri (`strings`) upstream ilə müqayisə; TDOANE-yə xas xüsusiyyətlərin siyahısı (ad, nə edir, upstream-də varmı, yenidən yazma çətinliyi: asan/orta/çətin).
- [ ] Step 2: Siyahı istifadəçiyə təqdim edilir; seçdiyi xüsusiyyətlər ayrıca plan olur.
- [ ] Step 3: Commit `docs: TDOANE C++ differences`.
