# Anime Games — dizayn (Mərhələ 2)

## Niyə
Yu-Gi-Oh animelərindəki duelləri animedəki kartlar və effektlərlə oynamaq: personajı seçirsən,
onun animedə istifadə etdiyi deste ilə oynayırsan. Həm də anime kartlarını orijinal kartlarla
birlikdə, toqquşma olmadan istifadə etmək.

## Məqsədlər
- **Anime kartları**: Project Ignis (EDOPro) "unofficial" kolleksiyasından ~5 880 anime/manqa/oyun kartı
  (AGPL-3.0; bizim kod GPL v2+ olduğu üçün birlikdə istifadə oluna bilər). Hədəf: ≥90%-i bizim
  mühərrikdə xətasız yüklənsin (indi 50%).
- **Rejimlər** (otaq yaradanda "Allowed Cards"): `TCG` (yalnız orijinal), `Anime` (yalnız anime kartları),
  `Anime + TCG` (ikisi birlikdə).
- **Anime Games bölməsi** (əsas menyuda yeni düymə): Seriya → Personaj → Deste.
  - Seriyalar (bu sıra ilə): Duel Monsters, GX, 5D's, ARC-V, VRAINS, Sevens.
  - Hər seriyada: baş qəhrəman, rəqib, dostlar, düşmənlər (Zorc, Paradius/Dartz, Dark Signers və s.).
  - Hər personajın animedə istifadə etdiyi bir və ya bir neçə deste (məs. "Yugi — Battle City").
  - Seçdikdən sonra: Host (LAN) və ya qoşul — deste avtomatik seçilir, rejim `Anime + TCG`.
- **Zorc Necrophades** və bazada olmayan digər ikonik kartlar: öz fan kart ID aralığımızda yazılır.
- **Kart şəkli olmayan kartlar** üçün avtomatik kart şəkli: çərçivə (növə görə rəng), ad, atribut,
  səviyyə, effekt mətni, ATK/DEF. Rəsm yerində sadə fon.

## Məqsəd olmayanlar
- Personaj rəsmləri, 3D modellər (Mərhələ 3, orijinal personajlarla).
- Rəsmi anime rəsmlərinin kopyalanması.

## Qəbul edilməz
- Real kartların ID-ləri ilə toqquşma; bir kartın iki skripti.
- Anime kartının `TCG` rejimində deste yoxlamasından keçməsi.

## Yanaşmalar
- **A (seçildi):** bizim mühərrikdə EDOPro köməkçi kitabxanalarının uyğunluq qatı (Lua + lazım olan
  C++ funksiyaları). Oflayn host, TDOANE kartları, bütün görülən iş qalır.
- B: mühərriki EDOPro ilə əvəz etmək — anime kartları dərhal işləyir, amma görülən iş atılır.
- C: anime kartlarını əl ilə yazmaq — minlərlə kart üçün çox yavaş.

## Mənim qərarlarım (düzəldə bilərsən)
- **ID aralıqları**: real kartlar < 100 000 000; Project Ignis 100M–599M; TDOANE anime 700M; TDOANE xüsusi
  800M; **bizim fan kartlar 900 000 000+**. TDOANE-nin 700M anime kartları Project Ignis-də daha yaxşı
  versiyası olanda gizlədilir (ikiqat kart olmasın).
- Anime datası ayrıca faylda: `expansions/anime.cdb` + `expansions/script/` — orijinal baza toxunulmur.
- Kart siniflənməsi: bazadakı `ot` sahəsi — anime kartları `Custom (0x4)`; menyuda adı "Anime".
- Desteler `deck/Anime - <Seriya>/<Personaj> - <Hissə>.ydk` qovluqlarında; oyunun mövcud deste
  kateqoriyası menyusu bunları seriyaya görə göstərir.
- Deste siyahıları animedə göstərilən kartlardan (Yugipedia-nın "anime deck" səhifələri) yığılır;
  bazada olmayan kart ən yaxın analoqla əvəz olunur və faylda qeyd edilir.
- **Xüsusi qaydalar**:
  - ARC-V-dəki Action Card/Action Field qaydası — Project Ignis skriptləri dəstəkləyirsə qoşulur,
    yoxsa Action kartsız oynanır.
  - **Sevens Rush Duel-dir** (başqa oyun qaydaları). Bizim mühərrik Rush qaydalarını bilmir —
    Sevens ən sona qalır və ayrıca qiymətləndirilir.
- Personajlar ekranda yalnız adla və rolla (qəhrəman / rəqib / dost / düşmən) göstərilir.

## Mərhələlər
1. Uyğunluq qatı + `script_check` ilə ≥90% (ölçülə bilən).
2. Rejimlər (TCG / Anime / Anime + TCG) + deste yoxlaması.
3. Kart şəkli generatoru.
4. Anime Games menyusu (Seriya → Personaj → Deste).
5. Desteler: Duel Monsters → GX → 5D's → ARC-V → VRAINS; Zorc Necrophades və çatışmayan ikonik kartlar.
6. Sevens (Rush Duel) — ayrıca qiymətləndirmə.
