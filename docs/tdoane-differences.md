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
| 1 | **Kart mətnləri DE / FR / ES** | `MultiLanguage/<dil>/cards.cdb` + `strings.conf`: almanca, fransızca, ispanca kart adları və effektləri | Yoxdur. Bizim `language` ayarı en/az/tr/ru-nu dəstəkləyir | **Asan**: data hazırdır, bizim `locales/<dil>/` sisteminə çevirmək kifayətdir |
| 2 | **Tam ekran** (`fullscreen`) | Oyunu tam ekranda açır | Yalnız `window_maximized` | **Asan**: Irrlicht `createDevice` parametri + ayar düyməsi |
| 3 | **GUI dəriləri** (`skins/`, `skin_index`) | Düymə, pəncərə və menyunun görünüşünü `skin.xml` ilə dəyişir | Yoxdur | **Orta**: Irrlicht üçün skin loader (CGUISkinSystem) əlavə etmək lazımdır |
| 4 | **Profil çərçivələri** (`textures/borders/`, 354 fayl) | Oyunçu adı/LP panelinin ətrafında bəzəkli çərçivə | Yoxdur | **Orta**: çərçivəni seçmək və şəbəkədə rəqibə göndərmək (bizim personaj mesajı kimi) |
| 5 | **Reytinq nişanları** (`textures/ranks/`, 21 fayl) | Onlayn reytinqə görə oyunçunun adının yanında nişan | Yoxdur | **Çətin / lazımsız**: TDOANE serverinin reytinq sistemi tələb olunur. Oflayn variantda yerli statistikaya görə (qələbə sayı) mümkündür |
| 6 | **Avatar, Gold/Platinum Member** | Onlayn hesabın şəkli və üzvlük nişanı | Yoxdur | **Lazımsız**: onlayn hesab və ödənişli üzvlük, oflayn versiyaya aid deyil |
| 7 | **HTTP (SFML Http)** | Server siyahısı, yeniləmə, hesab yoxlaması | Yoxdur | **Lazımsız**: hamısı TDOANE serverlərinə bağlıdır (158.69.x) |
| 8 | **Legend / Rush işarələri** (`legend.png`, `rush.png`) | Kartın üstündə "L" (Duel Links Legend) və "RUSH" nişanı | Yoxdur | **Asan**, amma TDOANE bazasında Rush kartı yoxdur (`ot` yalnız 0–4). Sevens planında lazım olsa əlavə olunar |
| 9 | **Kart sahəsi variantları** (`field-transparent2/3`) | Şəffaf sahə fonu | Qismən: upstream yalnız əsas variantı seçir | **Asan**: ayarda seçim |

## Tövsiyə

Oflayn versiya üçün dəyərli olanlar:
1. DE/FR/ES kart mətnləri (asan, data hazırdır).
2. Tam ekran (asan).
3. GUI dəriləri (orta).
4. Profil çərçivələri (orta, LAN-da rəqibə də görünür).

5–7-ci bəndlər onlayn hesab sistemidir və oflayn versiyaya aid deyil. Onlar tövsiyə olunmur.
