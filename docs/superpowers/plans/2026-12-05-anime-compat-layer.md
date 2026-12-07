# Anime kartları üçün EDOPro uyğunluq qatı — İcra Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Project Ignis-in ~5 880 anime kartının ≥90%-i bizim ocgcore-da xətasız yüklənsin, TDOANE kartları isə əvvəlki kimi işləsin.

**Architecture:** Anime skriptləri ayrıca Lua mühitində (`_ENV`) işləyir: `EDO` cədvəli `_G`-dən oxuyur, EDOPro-nun `utility.lua` / `proc_*.lua` kitabxanaları ora yüklənir. `aux`, `Duel`, `Debug` və sabitlər həmin mühitdə öz nüsxələrinə malikdir, ona görə TDOANE kartlarına toxunmur. `Card`/`Group`/`Effect` metodları (`c:Method()` ilə çağırılır) qlobal cədvələ əlavə edilir — ziddiyyət yoxdur (yoxlanıb). Çatışmayan 31 mühərrik funksiyası Lua-da shim kimi yazılır, lazım olanlar C++-da.

**Tech Stack:** ocgcore (C++), Lua 5.4, Python 3 (data birləşdirmə), `tools/script_check`.

**Spec:** `docs/2026-12-05-anime-games-design.md`

## Global Constraints
- TDOANE `script_check` nəticəsi dəyişməməlidir: `TOTAL 14612 FAIL 18` (`tools/script_check/known_failures.txt`).
- Anime kartları: ID 100 000 000 – 699 999 999 aralığında; real kartlar < 100 000 000.
- Anime mühitinə bizim mühərrikin sabit dəyərləri (`EFFECT_*`, `LOCATION_*` və s.) keçir; EDOPro-nun fərqli dəyərli sabitləri **istifadə olunmur** (səssiz səhv davranış olmasın).
- Lisenziya: Project Ignis skriptləri AGPL-3.0 — `expansions/anime/COPYING` və mənbə linki saxlanılır.

## Review Focus
1. EDOPro sabiti bizimkindən fərqli rəqəmlə → anime kartı səhv effekt qeydə alır, xəta vermədən. → Task 1 testi (ziddiyyət siyahısı = 0 həll olunmamış).
2. TDOANE-nin 100M–200M aralığındakı 33 kartı Project Ignis ID-ləri ilə üst-üstə düşür → bir kart iki skriptlə. → Task 4 testi.
3. Anime kartı `Duel.X`-i dəyişir → TDOANE kartının davranışı dəyişir. → Task 2 testi (TDOANE nəticəsi sabit).
4. Eyni duelda TDOANE və anime kartları birlikdə (Anime + TCG rejimi) → hər iki mühit eyni duel obyektində. → Task 2 testi.
5. Skript yükləmə xətası bütün duel-i dayandırır → yalnız həmin kart effektsiz qalır. → Task 4 (checker hər kartı ayrıca yoxlayır).

---

### Task 1: Sabitlərin müqayisəsi

**Files:** Create `tools/edopro_compat/compare_constants.py`, output `tools/edopro_compat/constant_conflicts.txt`

- [ ] Bizim `script/constant.lua` ilə EDOPro `constant.lua`, `archetype_setcode_constants.lua`, `card_counter_constants.lua` müqayisə: (a) yalnız EDOPro-da olanlar, (b) eyni ad fərqli dəyər.
- [ ] (b) siyahısındakı hər sabit üçün qərar: bizim mühərrikdə eyni məna başqa adladırsa xəritə, yoxsa həmin sabiti istifadə edən kartlar "dəstəklənmir" siyahısına.
- [ ] Commit.

### Task 2: Ayrıca Lua mühiti (ocgcore)

**Files:** Modify `ocgcore/interpreter.cpp` (`load_script`, konstruktor), `ocgcore/interpreter.h`; Create `script/edopro/env.lua`

**Interfaces:** Produces: Lua qlobalı `EDO_ENV` (cədvəl); `interpreter::load_script(name, env_ref)`; kart kodu 100M–699M olanda skript `EDO_ENV` ilə yüklənir.

- [ ] Test: `script_check` TDOANE → `TOTAL 14612 FAIL 18` (dəyişməz); yeni test `tools/script_check/mixed_duel` — bir duelda TDOANE kartı (`89631139` Blue-Eyes) və anime kartı yüklənir, ikisi də xətasız.
- [ ] `env.lua`: `EDO_ENV = setmetatable({Duel=setmetatable({}, {__index=Duel}), Debug=..., Auxiliary={}, aux=...}, {__index=_G})`, EDOPro kitabxanalarını `EDO_ENV`-ə yükləyən `edo_load(name)`.
- [ ] C++: `load_script` chunk-u yükləyib `_ENV` upvalue-nu `EDO_ENV` ilə əvəz edir (anime aralığı üçün).
- [ ] Testlər keçir; commit.

### Task 3: Çatışmayan mühərrik funksiyaları (shim)

**Files:** Create `script/edopro/shims.lua`

- [ ] 31 funksiya: `Duel.LoadScript` (EDO_ENV-ə yükləyir, təkrar yükləmir), `Duel.EnableUnofficialProc/Race/Attribute` (no-op), `Duel.IsDuelType` (false, `DUEL_*` bayraqları), `Duel.SetPossibleOperationInfo` (→ `SetOperationInfo`-suz no-op), `Duel.GetPlayerEffect`, `Duel.GetRandomNumber` (→ `Duel.GetRandomNumber` yoxdursa `Duel.TossDice` əsaslı), Deck Master funksiyaları (false / nil), Action Card funksiyaları (false), qalanları bacardıqca ekvivalentlə, bacarmırsa xəta ilə ("unsupported").
- [ ] Test: `script_check` anime → FAIL sayı azalır; nəticə qeyd olunur.
- [ ] Commit.

### Task 4: Anime datası + ≥90%

**Files:** Create `tools/edopro_compat/build_anime_data.py`, `expansions/anime/cards.cdb`, `expansions/anime/script/`, `expansions/anime/COPYING`; Modify client `DataManager` / script reader yolları (expansions/anime).

- [ ] Project Ignis `cards-unofficial.cdb` + `unofficial/*.lua` → `expansions/anime/`; TDOANE ilə üst-üstə düşən ID-lər yoxlanır (Review Focus 2): üst-üstə düşən varsa TDOANE kartı qalır, anime kartı yeni ID alır (alias xəritəsi faylda).
- [ ] `script_check expansions/anime/cards.cdb <script yolları>` → hədəf `FAIL ≤ 10%`; qalanlar `expansions/anime/known_failures.txt`.
- [ ] Oyunda (Linux, Xvfb) anime kartı axtarışda görünür və deck-ə əlavə olunur (ekran görüntüsü).
- [ ] CI paketinə `expansions/anime` daxil edilir; commit + push.
