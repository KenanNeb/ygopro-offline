# 3D personajlar — dizayn (Mərhələ 3)

## Niyə
Duel zamanı hər oyunçunun seçdiyi personaj sahənin yanında dayanıb canlı görünsün və hücum
edəndə hücum hərəkəti etsin — duel daha "anime" hissi versin.

## Məqsədlər
- İki orijinal personaj:
  - **Kai Valen** (qəhrəman): tünd firuzəyi tikanlı saç, bir tutamı ağ; tünd göy, qızılı haşiyəli
    qolsuz uzun plaş; barmaqsız əlcək; biləyində aypara-bıçaq formalı duel diski.
    Dayanma: plaşı yüngül tərpənir, diskli qolu önə tutub sakit nəfəs alır.
    Hücum: irəli addım, qolu güclə irəli uzadıb rəqibi göstərir, diskdən firuzəyi işıq zolağı.
  - **Nyra Vex** (rəqib/düşmən): hündür, gümüşü yüksək at quyruğu, bir gözündə yarım maska;
    qırmızı-qara zirehli uzun palto; pəncəli qolçaq duel diski.
    Dayanma: qolları qoşulu, arabir başını əyib təkəbbürlə baxır.
    Hücum: qolunu geniş yarımdairə ilə yelləyir, arxasınca qırmızı alov izi.
- Hər oyunçunun personajı duel ekranında öz tərəfində: **sən — sol aşağı künc** (kart məlumatı
  panelinin sağı, əl kartlarının solu), **rəqib — sağ yuxarı künc** (LP zolağının altı). Kartları örtmür.
- Daim **dayanma** animasiyası (dövrü); oyunçu **hücum elan edəndə** bir dəfə **hücum** animasiyası,
  sonra yenə dayanma.
- Personaj seçimi: duel otağında deste seçiminin yanında (Kai / Nyra / Yox). Seçim yadda qalır.
- Rəqibin seçdiyi personaj da görünür (seçim duel başlayanda digər oyunçuya göndərilir).

## Məqsəd olmayanlar (bu mərhələdə)
- Çağırma, zərər alma, qələbə/məğlubiyyət animasiyaları (sonra əlavə oluna bilər).
- Oyunun içində fırlanan canlı 3D model (Yanaşma A — seçilmədi).
- Səs/danışıq.

## Qəbul edilməz
- Real Yu-Gi-Oh personajlarına bənzəyən görünüş.
- Personajın kartları, LP-ni və ya düymələri örtməsi.
- Personaj fayllarının olmaması oyunu dayandırsın (fayl yoxdursa sadəcə personaj görünmür).
- Bizim oyunun köhnə versiyası ilə qoşulan oyunçunun xəta alması (bax: Şəbəkə).

## Yanaşmalar
- **B (seçildi): 3D modeldən əvvəlcədən render olunmuş animasiya.** Modellər bir dəfə kompüterdə
  render olunur (oyun kamerasının bucağından, yaxşı işıq və kölgə ilə), oyunda kadr ardıcıllığı
  (flipbook) kimi göstərilir. Ən gözəl görünüş, ən sadə və etibarlı oyun kodu; bucaq sabitdir
  (oyun kamerası onsuz da sabitdir).
- A: oyunda canlı 3D (Irrlicht `.b3d`) — GLB→B3D konvertoru və köhnə işıqlandırma lazım; seçilmədi.

## Necə qurulur (qərarlar)
### 1. Modellər (Higgsfield — sənin hesabına artıq qoşulub)
- Hər personaj üçün: (1) konsept şəkli — təsvirdən, tam boy, önə baxan, qollar yana açıq (T/A-poza),
  sadə fon; (2) şəkildən 3D model (image-to-3D, tekstura ilə); (3) avtomatik skelet (rigging) və
  animasiya kitabxanasından **dayanma** və **hücum** klipləri. Çıxış: GLB (skelet + animasiyalar).
- Mənbə fayllar `assets/characters/<id>/` (konsept şəkli, GLB-lər, istifadə olunan prompt-lar).
- Kredit: sənin Higgsfield hesabından. Hər addımdan əvvəl qiyməti soruşub göstərirəm, sən təsdiqləyirsən.
- Konsept şəkli sənə göstərilir; bəyənmədiyin halda 3D addımına keçmədən dəyişirik.

### 2. Render (bir dəfə, alətlə)
- `tools/characters/render_sprites.py` — headless Blender: GLB-ni açır, sabit kamera
  (3/4 öndən, bir az yuxarıdan), 3 nöqtəli işıq, şəffaf fon; hər animasiyanı kadr-kadr render edir.
- Kadr ölçüsü 320×400, 24 kadr/san; dayanma ~2 san (48 kadr, dövrü), hücum ~1.2 san (~29 kadr).
- Çıxış: `characters/<id>/idle.png`, `characters/<id>/attack.png` — kadrlar yan-yana (sprite sheet)
  + `characters/<id>/character.conf` (ad, kadr ölçüsü, kadr sayı, fps, ayaq nöqtəsi).
- Rəqib tərəfi üçün eyni kadrlar **güzgü kimi çevrilir** (sola baxır) — ayrıca render yoxdur.

### 3. Oyunda göstərmək
- Yeni `gframe/character_view.h/.cpp`: personajı yükləyir (`characters/<id>/`), vaxta görə kadr seçir,
  `DrawCharacters()` duel ekranında sahədən sonra, GUI-dən əvvəl çəkir (2D, şəffaf).
- Yerlər (1024×640 əsas ölçüdə, `Resize()` ilə miqyaslanır):
  sən — `(305, 430)–(465, 640)`, rəqib — `(850, 45)–(1010, 245)`.
- Hücum: `MSG_ATTACK` gələndə hücum edən oyunçunun personajı hücum animasiyasını bir dəfə oynayır.
- Personaj seçimi: duel otağında yeni siyahı (Kai Valen / Nyra Vex / Yox); `system.conf`-da `character = <id>`.

### 4. Şəbəkə
- Duel otağına girəndə klient öz personaj ID-sini göndərir: yeni `CTOS_CHARACTER` paketi
  (`uint8 id`); server onu otaqdakı digər oyunçulara `STOC_CHARACTER` (`uint8 pos, uint8 id`) kimi ötürür.
- Köhnə klient bu paketləri bilmir → server göndərməyəndə rəqib "Yox" sayılır; bilinməyən paket
  köhnə klientdə nəzərə alınmır (yoxlanılacaq; alınmasa `PRO_VERSION` artırılır və bu qeyd olunur).

## Testlər
- `character_view` üçün: kadr seçimi vaxta görə (dövrü dayanma, birdəfəlik hücum, sonra dayanmaya qayıtma).
- Şəbəkə: `tools/tests/ygo_client.py` ilə iki klient — biri `CTOS_CHARACTER 1` göndərir, digəri `STOC_CHARACTER` alır.
- Ekran görüntüsü: tapmaca duelində personajlar yerində, kartları örtmür; hücumdan sonra hücum kadrı.

## Qalan qərarlar (icraçının)
- Kamera bucağı və işığın dəqiq dəyərləri, render keyfiyyəti.
- Sprite sheet-lərin sıxılması (PNG optimallaşdırma).
