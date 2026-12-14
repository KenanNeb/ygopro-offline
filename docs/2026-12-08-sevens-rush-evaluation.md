# Sevens (Rush Duel): qiymətləndirmə

Anime Games dizaynının 6-cı mərhələsi. Sual: bizim mühərrikdə Sevens duelləri oynana bilərmi, və nə qədər iş tələb edir?

## Nə var

- **Kartlar**: Project Ignis BabelCDB `cards-rush.cdb`: 3 668 Rush kartı (ID 160 000 000+), bizim
  ID aralıqları ilə toqquşmur.
- **Skriptlər**: Project Ignis CardScripts `rush/`: 3 251 skript, `proc_rush.lua` (Legend, Rush
  qaydaları) və `proc_maximum.lua` (Maximum Çağırma). Lisenziya anime kartları ilə eynidir (AGPL-3.0).
- **TDOANE**: Rush kartı yoxdur (`ot` yalnız 0–4). Yalnız `textures/rush.png` nişanı var.

## Ölçmə: skriptlər bizim uyğunluq qatında yüklənirmi?

Rush skriptlərini anime kartları kimi (`build_bundle.convert_card`) çevirib `script_check` ilə yoxladım:

```
TOTAL 3668 FAIL 361
```

- 355 xəta `Duel.LoadCardScriptAlias` ilə bağlıdır: bizim shim onu `LoadCardScript`-ə yönləndirir, amma
  alias kartının cədvəl adını düzəltmir. Bu **asan** düzəlir.
- 4 kartın skripti yoxdur (436 Normal canavar skriptsizdir, bu normaldır).
- 3 xəta parametr tipi ilə bağlıdır.

Shim düzəlişindən sonra yükləmə ≈ 99.8% olacaq. **Amma yüklənmək düzgün oynamaq demək deyil**: bütün
Rush skriptləri mühərrikin Rush rejimində işlədiyini fərz edir.

### 1-ci addım edildi (2026-12-08)

`build_bundle.resolve_alias`: alternativ rəsm skriptləri (`Duel.LoadCardScriptAlias(X)`, X rəqəm və ya
`CARD_*` sabiti) build zamanı orijinal skriptlə əvəz olunur; `id` orijinal kod qalır (EDOPro-da olduğu kimi).
Lua-da həll mümkün deyil: mühərrik skript yüklənərkən `Duel.CreateToken`-ə icazə vermir.

Yoxlama: `python3 tools/edopro_compat/check_rush.py <CardScripts> <cards-rush.cdb> <iş qovluğu>`

```
TOTAL 3668 FAIL 6   (99.84%)
```

Qalan 6 kart: 3-nün skripti yoxdur (`160022200`, `160027200`, `160220000`); 3-ü
`Effect.SetLabelObject`-ə Lua cədvəli verir (`160018042`, `160018053`, `160025047`), bizim mühərrik
yalnız Card/Effect/Group qəbul edir.

### 2-ci addım edildi (2026-12-08)

- ocgcore submodule əvəzinə repoda saxlanılır (`ocgcore/UPSTREAM`: upstream 5b97f8c), CI onu yığır.
- `start_duel` seçimi `DUEL_RUSH` (0x200) mühərrikdə bu qaydalara açılır: 3 sütunlu sahə (kənar zonalar və
  Ekstra Canavar Zonaları bağlıdır), Standby və Main Phase 2 yoxdur, ilk turda çəkmə, 5 karta qədər çəkmə,
  əl limiti yoxdur, limitsiz Normal Çağırma, tərs Hızlı Efekt prioriteti, Ritual canavarları Ekstra Destədə.
  "Trigger yalnız öz yerində" Master Rule 2020-də onsuz da belədir.
- `preset_duel_options()`: Rush kitabxanaları qaydalarını kartlar yüklənərkən qeyd edir, `start_duel`-dən
  əvvəl; `Duel.GetDuelOptions()` + shim `Duel.IsDuelType` EDOPro bayraqlarını bizimkilərə çevirir.
- Test: `tools/script_check/rush_test` (CI-də də) Rush və adi dueldə iki tur oynayır və qaydaları yoxlayır.
- Adi duellər dəyişməyib: TDOANE 14612/15, anime 5699/118 (əvvəlki kimi). Rush rejimində 3662/3668 kart yüklənir.

### 3-cü addım edildi (2026-12-08)

- `expansions/rush.cdb` + 3 251 skript (`tools/edopro_compat/build_rush.py`); CI kart şəkillərini çəkir.
- Kart hovuzu "Rush Duel" (`RULE_RUSH` = 6): otaq `DUEL_RUSH` ilə oynayır (tək, match, tag, replay);
  Rush kartları yalnız orada, orada da yalnız Rush kartları; hər növdən 1 Legend; Rush Ritual canavarları
  Ekstra Destədə; başlanğıc əl 4. Dedicated server: `--cards rush`.
- Sahə: Rush-da olmayan zonalar tündləşdirilir (3 sütun).
- Yoxlandı: LAN testləri (17/17) və ekranda həqiqi Rush dueli (oyun + server + test klienti).
- Hələ yoxdur: Maximum Çağırmanın görünüşü, Sevens desteleri.

### 4-cü addım edildi (2026-12-08)

- Mühərrik: EDOPro-nun `proc_maximum.lua`-su bizim uyğunluq qatında işləyir. Lazım olanlar:
  `Card.SetReasonPlayer` (boş), `Duel.MoveToField`-ə `zone=nil` ötürülməsi, və `Maximum.Operation`
  əvəzi (`EDO_PATCH_MAXIMUM`): mərkəz orta zonaya, [L] solundakı, [R] sağındakı zonaya düşür.
- Test: `tools/script_check/maximum_test` (CI-da): 3 hissə yerində, mərkəzin ATK-sı düzgün,
  yan hissələr hücum edə bilmir, skript xətası yoxdur.
- Klient: mühərrik yan hissələrə mərkəzin kodunu verir; klient onları adla ("<ad> [L]"/"[R]") tapıb
  öz şəkilləri ilə çəkir, üzərinə gələndə də onları göstərir. Yan hissələrin ATK/DEF yazısı gizlədilir,
  3 zona qızılı rənglə işarələnir. 31 Maximum setinin hamısı adla tapılır.

- Ekranda yoxlandı (Single Mode, `single/Rush - Maximum.lua`): 3 kartdan Maximum Çağırma, yan hissələr
  öz [L]/[R] şəkilləri ilə, yalnız mərkəzin ATK/səviyyəsi yazılır, 3 zona qızılı; birbaşa hücumla qələbə.
  Mühərrik yan hissələrin kodunu dəyişmir, ona görə klient hər iki halı tanıyır.
- Single Mode-da Rush: `Debug.ReloadFieldBegin(DUEL_RUSH, 5)` Rush qaydalarını açır; `MSG_RELOAD_FIELD`-də
  qayda baytının 0x80 biti klientə Rush olduğunu bildirir.

### 5-ci addım edildi (2026-12-08)

- Anime Games-də iki yeni seriya: **Sevens** (27 personaj, 42 deste) və **GO RUSH!!** (17 personaj,
  30 deste), Yugipedia-dan `tools/decks/fetch_anime_decks.py` ilə. Kartlar yalnız `rush.cdb`-dən;
  Maximum hissələri ([L]/[R]) də tapılır. Yalnız animedə olmuş kartlar (EDOPro-da da yoxdur)
  buraxılır: `decks/anime_missing.txt`.
- Bu seriyaların destəsi seçiləndə otaq avtomatik "Rush Duel" kartları və 4 kartlıq əllə açılır.
- Yoxlandı: ekranda Sevens → Yuga Ohdo → "Season 1 - Maximum" → Host: Rush Duel, əl 4, deste qəbul olunur.

### Qalıqlar düzəldildi (2026-12-08)

- Lua cədvəlini `Effect.SetLabelObject`-ə verən 3 kart (`160018042`, `160018053`, `160025047`) indi yüklənir
  (shim cədvəli effektin yanında saxlayır). Rush rejimində 3665/3668: qalan 3 kartın EDOPro-da da skripti yoxdur.
- Legend kartlarında "L", Rush kartlarında "RUSH" nişanı (TDOANE `textures/legend.png`, `rush.png`).

### Skriptsiz 3 "kart" (2026-12-12)

`160022200` "OuTerverSe", `160027200` "The Legacy of Zeil", `160220000` "The Mysterious Liliputians"
həqiqi kart deyil. BabelCDB-də onların `ot`-u 0x1200-dür: 0x1000 Project Ignis-in "gizli" (hidden) bayrağıdır.
Bunlar yalnız addır: başqa kartlar Qəbiristanlıqda bu ada çevrilir (`EFFECT_CHANGE_CODE`) və effektlər bu adı
axtarır (məs. "Knight of the Hollowed Grounds" Qəbiristanlıqdan 2 "The Legacy of Zeil" götürür). Ona görə
skriptləri heç yerdə yoxdur (CardScripts `rush/`-da da 404) və lazım deyil: verilənlər bazasındakı ad yazısı kifayətdir.

- Deste redaktoru bu yazıları göstərmir, deste yüklənəndə onları atır (`CardDataC::is_deckable`, EDOPro kimi).
- Test: `tools/script_check/name_cards_test` (CI-da): 3 adın Qəbiristanlıqda tətbiq olunması və bu adları
  axtaran effektlər (Knight of the Hollowed Grounds, The Connected Liliputians, OuTerverSe Acid Blob).

## Mühərrikdə çatışmayanlar

EDOPro Rush rejimini duel bayraqları ilə qurur:
`DUEL_MODE_RUSH = 3_COLUMNS_FIELD | NO_MAIN_PHASE_2 | NO_STANDBY_PHASE | 1ST_TURN_DRAW |
INVERTED_QUICK_PRIORITY | DRAW_UNTIL_5 | NO_HAND_LIMIT | UNLIMITED_SUMMONS | TRIGGER_ONLY_IN_LOCATION |
EXTRA_DECK_RITUAL`. Bizim ocgcore-da (`common.h`) bunların **heç biri yoxdur**.

| İş | Harada | Çətinlik |
|---|---|---|
| 3 sütunlu sahə (yalnız orta 3 canavar və 3 Büyü/Tuzaq zonası) | ocgcore `field.cpp` (boş zona sayı), klient sahə rəsmi və kliklər | Orta |
| Standby və Main Phase 2 yoxdur, ilk turda çəkmə | ocgcore `processor.cpp` faza ardıcıllığı | Asan |
| Çəkmə Aşamasında 5 karta qədər çəkmə, əl limiti yoxdur | ocgcore `processor.cpp` | Asan |
| Limitsiz Normal Çağırma | ocgcore `field.cpp` / `operations.cpp` (summon count) | Asan |
| Tərs Hızlı Efekt prioriteti | ocgcore zəncir prioriteti | Orta |
| Trigger yalnız öz yerində | ocgcore trigger yoxlaması | Orta |
| Maximum Çağırma: 3 kart bir canavar kimi (`TYPE_MAXIMUM 0x8000`, `SUMMON_TYPE_MAXIMUM`) | `proc_maximum.lua` + klientdə 3 kartı birləşmiş göstərmək | Çətin |
| Legend: destedə hər növdən 1 Legend (`EFFECT_IS_LEGEND`) | deste yoxlaması (`deck_manager`) + kartda "L" nişanı | Asan |
| Rush deste qaydaları: 40–60 kart, Ekstra 0–15 | `deck_manager` | Asan |
| Otaq ayarı: "Rush Duel" rejimi, duel bayrağı serverə və core-a | `netserver`, `single_duel`, Host menyusu | Orta |
| Sevens personaj desteleri (Yuga, Luke, Gakuto, Romin və s.) | `tools/decks`, Yugipedia | Orta |

## Qiymət

Bütövlükdə **böyük iş** (təxminən Anime Games-in uyğunluq qatı qədər): ocgcore-da 8 qayda bayrağı,
klientdə 3 sütunlu sahə və Maximum görünüşü, deste qaydaları, rejim seçimi, desteler.

Risk: Maximum Çağırma klientdə ən çətin hissədir. EDOPro onu 3 ayrı kart kimi saxlayır, ekranda isə
birləşmiş göstərir. Bizim klientdə bu sıfırdan yazılmalıdır.

## Tövsiyə olunan addımlar

1. `LoadCardScriptAlias` shim-ini düzəlt, `script_check` ilə ≥99% (asan, 1 saat).
2. ocgcore: `DUEL_MODE_RUSH` bayraqları (faza, çəkmə, çağırma limiti, 3 sütun), mövcud duellərə təsirsiz
   (bayraq yalnız Rush otağında qoyulur). Test: Rush otağında iki bot və ya iki klient dueli.
3. Klient: 3 sütunlu sahə, Legend nişanı, Rush deste qaydaları, Host menyusunda "Rush" rejimi.
4. Maximum Çağırma (klient görünüşü).
5. Sevens desteleri və Anime Games menyusunda Sevens seriyası.

Hər addım ayrıca işləyir: 1–3-dən sonra Maximum kartları olmadan Rush dueli oynamaq olar.
