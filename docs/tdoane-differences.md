# TDOANE ilə bizim versiyanın fərqləri

Müqayisə olunanlar: TDOANE `YGOPRO.exe` (2025-05-29), onun `system.conf`, `strings.conf`, `textures/`,
`skins/`, `MultiLanguage/` qovluqları, və bizim `main` budağımız (upstream ygopro + bizim əlavələr).

Kart datası (`cards.cdb`, `script/`, `pics/`) artıq bizdə var. Burada yalnız proqramın özündəki fərqlər var.

## Artıq bizdə olanlar (başqa adla)

| TDOANE açarı | Bizdə |
|---|---|
| `auto_monster_placing` | `automonsterpos` |
| `auto_spelltrap_placing` | `autospellpos` |
| `random_card_placing` | `randompos` |
| `auto_chain_order` | `autochain` |
| `no_delay_for_chain` | `waitchain` (tərsi) |
| `mute_chat` | `mute_opponent`, `mute_spectators` |
| `field2/3`, `f1–f3`, `cover2` | `image_manager` onları artıq yükləyir |
| `bot.conf` (WindBot) | var |
| Lua: `IsRankAbove`, `GetPreviousRankOnField` və s. | `script_check` ilə yoxlanıb, TDOANE skriptləri işləyir |

## TDOANE-yə xas olanlar

| # | Xüsusiyyət | Nə edir | Bizdə | Çətinlik |
|---|---|---|---|---|
| 1 | **Kart mətnləri DE / FR / ES** | `MultiLanguage/<dil>/cards.cdb` + `strings.conf`: almanca, fransızca, ispanca kart adları və effektləri | **Edildi**: `tools/i18n/import_tdoane.py` → `locales/{de,fr,es}/cards.cdb` (~13 900 kart hər dildə) | Asan |
| 2 | **Tam ekran** (`fullscreen`) | Oyunu tam ekranda açır | **Edildi**: F11 və Settings → Fullscreen | Asan |
| 3 | **GUI dəriləri** (`skins/`, `skin_index`) | Düymə, pəncərə və menyunun görünüşünü `skin.xml` ilə dəyişir | **Edildi**: Settings → GUI skin (`gframe/image_skin.cpp`) | Orta |
| 4 | **Profil çərçivələri** (`textures/borders/`, 354 fayl) | Oyunçu adı/LP panelinin ətrafında bəzəkli çərçivə | **Edildi**: Settings → Profile frame, LAN-da rəqibə də görünür | Orta |
| 5 | **Reytinq nişanları** (`textures/ranks/`, 21 fayl) | Onlayn reytinqə görə oyunçunun adının yanında nişan | **Edildi (yerli)**: bu kompüterdə qazanılan duellərin sayına görə 21 pillə (`player_stats.conf`, `gframe/player_rank.cpp`); nişan adın yanında görünür, LAN-da rəqibə də göndərilir; Settings-də pillə və qələbə/məğlubiyyət sayı | Orta |
| 6 | **Avatar, Gold/Platinum Member** | Onlayn hesabın şəkli və üzvlük nişanı | Yoxdur | **Lazımsız**: onlayn hesab və ödənişli üzvlük, oflayn versiyaya aid deyil |
| 7 | **HTTP (SFML Http)** | Server siyahısı, yeniləmə, hesab yoxlaması | **Server siyahısı edildi**: Settings → Server list URL-də öz ünvanın, LAN pəncərəsində "Download server list" siyahını yükləyir (`Ad\|host\|port` sətirləri, `gframe/server_list.cpp`, `gframe/http_get.cpp`), son siyahı `serverlist.txt`-də qalır. Yeniləmə və hesab yoxlaması yoxdur | Yeniləmə və hesab yoxlaması **lazımsız**: TDOANE serverlərinə (158.69.x) bağlıdır |
| 8 | **Legend / Rush işarələri** (`legend.png`, `rush.png`) | Kartın üstündə "L" (Duel Links Legend) və "RUSH" nişanı | **Edildi**: deste redaktorunda və kart şəklində "L" və "RUSH" nişanları | Asan |
| 9 | **Kart sahəsi variantları** (`field`, `field-transparent`, `field-transparent3`) | Şəffaf sahə fonu | **Edildi**: Settings → Field background (`field_style`): Stadium (TDOANE kimi: sahə `bg.jpg`-də çəkilib, üstündə yalnız `field3.png`, yəni Ekstra Canavar Zonaları), Transparent (`field-transparent3`), Transparent darker (`field-transparent`), Transparent lighter (`field` + `field3`). Master Rule 3 üçün `field2`/`field-transparent2` qalır | Asan |

## Tövsiyə

Oflayn versiya üçün dəyərli olanlar:
1. DE/FR/ES kart mətnləri (asan, data hazırdır).
2. Tam ekran (asan).
3. GUI dəriləri (orta).
4. Profil çərçivələri (orta, LAN-da rəqibə də görünür).

5–7-ci bəndlər onlayn hesab sistemidir və oflayn versiyaya aid deyil. Onlar tövsiyə olunmur.
