# YGOPro XR (prototip)

Oyunun VR (Meta Quest, PC VR), telefonla AR versiyası və telefon tətbiqləri (Android, iPhone: oyun, VR, AR). Brauzerdə WebXR və three.js ilə işləyir,
kart bazası (`cards.cdb`, `locales/*/cards.cdb`) və personaj şəkilləri (`textures/avatar/`) əsas oyundan götürülür.

Duel həqiqi qayda mühərriki ilə gedir: masaüstü oyunun nüvəsi (ocgcore) və Lua kart skriptləri WebAssembly-yə
yığılıb brauzerdə işləyir. Siz kompüter rəqibinə qarşı oynayırsınız. Kartı seçəndə onunla nə etmək olar
(çağırmaq, gizli qoymaq, aktivləşdirmək, hücum) düymə kimi görünür; kart seçilməyəndə fazanı dəyişən düymələr
görünür. Duel hədəf, zona, mövqe, zəncirə cavab, bəli/xeyr kimi bir seçim istəyəndə sual yuxarıda yazılır,
seçilə bilən kartlar və zonalar masada işıqlanır, cavab düymələri aşağıda (VR-da paneldə) çıxır.

## İşə salmaq

Node.js 20+ və Python 3 lazımdır.

```
cd xr
npm install
npm run data
npm run dev
```

Qayda mühərrikinin WebAssembly faylları (`public/core/`) GitHub Actions-da yığılır: "XR prototype" iş
axınının `ygopro-xr` artefaktında hazır sayt var. Özünüz yığmaq üçün Emscripten SDK və Lua 5.4 mənbəyi lazımdır:
`bash core/build.sh /yol/lua-5.4.8/src`. Mühərrik faylları olmayanda sərbəst masa açılır.

Brauzerdə göstərilən ünvanı açın. Siçanla masanı fırladın, karta toxunub seçin, sonra zonaya toxunub qoyun.

## Telefonda AR (Android, Chrome)

WebXR yalnız HTTPS səhifədə açılır. Kompüter və telefon eyni Wi-Fi-dadırsa:

```
cd xr
npm run dev:phone
```

Terminalda çıxan `https://192.168...` ünvanını telefonda Chrome ilə açın, sertifikat xəbərdarlığını keçin
(öz kompüterinizin sertifikatıdır), **AR-ı aç** düyməsinə basın. Kameranı stola tutun, sarı halqa görünəndə
stola toxunun: duel masası ora qoyulur.
Halqa yalnız düz, üfüqi səthdə (stol, döşəmə) görünür, divarda yox. Telefon dəstəkləyirsə, masa lövbərə
(anchor) bağlanır və telefon otağı daha yaxşı tanıdıqca yerindən sürüşmür.

## Telefon tətbiqləri (Android və iPhone)

Eyni veb versiya (qayda mühərriki də daxil) hər telefonda üç ayrı tətbiq kimi yığılır və internetsiz işləyir:

| Tətbiq | Android paketi | iPhone hədəfi | Nə edir |
|---|---|---|---|
| **YGOPro** | `local.ygopro.game` | `YGOProGame` | duel 3D masada, barmaqla oynanır |
| **YGOPro VR** | `local.ygopro.vr` | `YGOProVR` | telefon VR: ekran iki gözə bölünür (karton və ya plastik telefon başlığı üçün), baxış başla dönür |
| **YGOPro AR** | `local.ygopro.ar` | `YGOProXR` | kamera ilə həqiqi stolun üstündə duel (Android-də ARCore, iPhone-da ARKit) |

Səhifə hansı tətbiqdə açıldığını tətbiqdən öyrənir (`src/native.js`): oyun tətbiqində VR/AR düyməsi yoxdur,
VR tətbiqində **VR-a gir**, AR tətbiqində **AR-ı aç** düyməsi var.

### Menyu

Tətbiq (və veb versiya) menyu ilə açılır (`src/menu.js`). Hamısı masaüstü oyunun öz faylları və qaydaları ilədir:

- **Kompüterə qarşı duel:** öz destəni və rəqibin destəsini (və ya təsadüfi destə) seçirsən, rəqibin səviyyəsi
  **Asan**, **Orta** və ya **Çətin** olur. Kompüter rəqibi masaüstü oyunun özününküdür (`gframe/duel_ai.cpp`):
  qayda mühərriki ilə birlikdə WebAssembly-yə yığılır, ona görə telefonda da eyni cür oynayır.
- **Hekayə:** "Odlar Kubokunun yolu", masaüstündəki 6 fəsil (`story/`). Fəsillər bir-bir açılır, ilk qələbə
  rəqibin destəsini ("Hekayədən qazanılan" siyahısına), gümüş və qızıl postamenti və alov duel diskini verir.
- **Destə redaktoru:** oyunun bütün kartları (`cards.cdb` və `expansions/*.cdb`) arasında ad ilə axtarış,
  əsas və əlavə destə, masaüstündəki qaydalar (40-60 kart, əlavə destə 15, bir kartdan 3, qadağan siyahısı
  `lflist.conf`). Hazır destələrdən (`deck/`) köçürmək olar.
- **Personaj:** personaj redaktoru (geyim, saç, üz ... duel diski) və postament; seçilən personaj masanın yanında
  postamentin üstündə dayanır.
- **Arena:** duelin keçdiyi yer: Kolizey, Vulkan, Buz məbədi, Səma adaları, Neon şəhər. **Təsadüfi** (ilkin seçim)
  hər duelə başqa arena verir. Arena VR-da görünür; oyun və AR tətbiqlərində bu düymə yoxdur və şəkillər yüklənmir.
- **Canavarlar** (VR və AR): çağırılan canavarlar 3D görünsün (ilkin seçim), ya da yalnız kartlar. Dueldə
  **Canavarlar: 3D / kart** düyməsi də bunu dərhal dəyişir. Seçim yadda qalır, oyun tətbiqində bu düymə yoxdur.

Destələr, hekayədə irəliləyiş və personaj telefonda (səhifənin `localStorage`-ında) saxlanır. Duel zamanı
**Menyu** düyməsi duelin bitəcəyini soruşub menyuya qaytarır, duel bitəndə nəticə menyuda göstərilir.
Kartların mətnləri və skriptləri hissə-hissə (`data/text/`, `data/script/`) yazılır və duel yalnız öz destələrinə
lazım olanları oxuyur; veb versiya onları hamısını əvvəlcədən yükləmir, oxuduqca saxlayır.

**Telefon VR:** **VR-a gir** basın və telefonu yan tutub başlığa qoyun. Masa qarşınızda açılır, ortadakı sarı halqa
göstəricidir: karta və ya paneldəki düyməyə baxıb ekrana (başlığın düyməsinə) toxunun. **Masanı qarşına gətir**
düyməsi baxış istiqamətini sıfırlayır, **VR-dan çıx** (Android-də Geri düyməsi də) adi ekrana qaytarır.
Meta Quest kimi başlıqlarda isə veb versiya brauzerdə açılır (aşağıda, "VR").

### Android

CI ("XR prototype" iş axını) üç APK-nı yığır, `ygopro-android` artefaktında `ygopro-game.apk`, `ygopro-vr.apk`,
`ygopro-ar.apk` olur. APK-nı telefona köçürüb açın; telefon "naməlum mənbədən quraşdırma" icazəsi istəyəcək.
AR tətbiqi üçün telefonda "Google Play Services for AR" lazımdır (ARCore dəstəkləyən telefonlarda Play Market özü təklif edir).

Özünüz yığmaq üçün JDK 17 və Android SDK (məsələn Android Studio) lazımdır: əvvəl qayda mühərrikini qurun
(`core/build.sh`), sonra `cd xr && npm run android`. APK-lar `android/app/build/outputs/apk/` altındadır.
`xr/android` qovluğunu Android Studio-da da açmaq olar. CI-dakı APK-lar sınaq (debug) açarı ilə imzalanır;
Google Play üçün Android Studio-da **Build > Generate Signed App Bundle** ilə öz açarınızla imzalanmış paket yığılır.

### iPhone

iPhone-da Safari WebXR açmır, ona görə AR tətbiqində kameranı və stol tanımanı ARKit edir: səhifə kameranın
şəklinin üstündə şəffaf açılır və masanı ARKit-in lövbərinə bağlayır.

Lazım olanlar: Mac, Xcode və [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

1. Qayda mühərrikini qurun (`core/build.sh`, yuxarıda), sonra `cd xr && npm run ios`. Bu, veb versiyanı
   yığır, `ios/web` qovluğuna köçürür və `ios/YGOProXR.xcodeproj` faylını yaradır (üç hədəf: `YGOProGame`, `YGOProVR`, `YGOProXR`).
2. `ios/YGOProXR.xcodeproj` faylını Xcode-da açın, yuxarıda hədəfi seçin, **Signing & Capabilities** bölməsində öz Apple
   hesabınızı (Team) seçin, lazım olsa Bundle Identifier-i dəyişin.
3. iPhone-u kabellə qoşun və **Run** basın. AR tətbiqində **AR-ı aç**, kameraya icazə verin, sarı halqa düz
   səthdə görünəndə toxunun. **Kameranı bağla** düyməsi adi 3D masaya qaytarır.

Pulsuz Apple hesabı ilə tətbiq öz iPhone-unuza 7 günlük qoyulur, sonra yenidən Xcode-dan qoymaq lazımdır.
TestFlight və App Store üçün Apple Developer Program (ildə 99 dollar) lazımdır.

**Mac olmadan (Windows):** CI hər dəfə üç tətbiqi imzasız `.ipa` faylı kimi də yığır: `ygopro-ios-unsigned`
artefaktında `ygopro-game.ipa`, `ygopro-vr.ipa`, `ygopro-ar.ipa` olur (14 gün qalır). [Sideloadly](https://sideloadly.io)
faylı quraşdırarkən öz Apple hesabınızla imzalayır. Windows-da iTunes və iCloud-un Microsoft Store versiyası yox,
saytdan yüklənən versiyası lazımdır. iPhone-da (iOS 16 və sonra) **Ayarlar > Məxfilik və təhlükəsizlik > Developer Mode**
açılmalı, quraşdırandan sonra **Ayarlar > Ümumi > VPN və cihaz idarəetməsi** bölməsində Apple hesabınıza etibar
edilməlidir. Pulsuz hesabla eyni vaxtda ən çox 3 tətbiq qoyulur və hər biri 7 gün işləyir. CI üç tətbiqi hər dəfə Mac
maşınında yığır və iPhone simulyatorunda sınayır: duel səhifəsi hər üç tətbiq kimi WebKit-də açılır və
qayda mühərrikinin kartları payladığı yoxlanır. Simulyatorda kamera olmadığından AR orada sınanmır.

### Telefon tətbiqlərində hələ olmayanlar

Telefon tətbiqləri bu veb versiyanın imkanları ilə işləyir. Masaüstü oyunun hekayə rejimi, çətinlik səviyyələri,
destə redaktoru və personaj redaktoru telefon tətbiqlərində hələ yoxdur; duel iki nümunə destə ilə kompüter rəqibinə qarşı gedir.

## Arenalar (Blender)

Vulkan, Buz məbədi, Səma adaları və Neon şəhər arenaları Blender-də kodla qurulur: hər birinin öz faylı var
(`tools/arenas/volcano.py`, `ice.py`, `islands.py`, `neon.py`), ortaq hissələr `common.py`-dədir. Hər arena iki şəkil verir:
otağın ətrafını dolanan divar (4096x1024, `src/duelists.js`-dəki silindrə dəqiq uyğun) və masanın altındakı döşəmə
(1024x1024); üstəlik menyu üçün kiçik şəkil. Şəkillər `public/arenas/` qovluğundadır.

Yenidən qurmaq üçün (Blender 5.x):

```sh
cd xr
blender -b --python tools/arenas/build.py                                # dördü də
blender -b --python tools/arenas/build.py -- ice --size 0.25 --out /tmp  # birinin tez, kiçik sınağı
```

Blender-in Python modulu ilə də olur: `pip install bpy`, sonra `python tools/arenas/build.py`. `--blend qovluq` səhnəni
Blender-də açılan `.blend` faylı kimi də saxlayır. Yeni arena üçün `build()` funksiyası olan bir fayl yazın, onu `build.py`-dəki
siyahıya, `src/arenas.js`-ə (skriptin yazdığı `sky` rəngi ilə) və `src/menutext.js`-dəki adlara əlavə edin.

## Oflayn paket (internetsiz)

Yığılmış versiya (`npm run build`) bir dəfə HTTPS ünvandan açılanda bütün faylları (kart bazası, skriptlər,
mühərrik, şəkillər) cihazda saxlayır və sonra internetsiz də açılır. Bu bir dəfə olanda solda aşağıda
"Oyun cihazda saxlandı" yazılır. Android Chrome-da **Quraşdır** düyməsi oyunu ana ekrana tətbiq kimi əlavə edir.
Yeni versiya çıxanda **Yenilə** düyməsi görünür; duel ortasında özbaşına dəyişmir.

Telefonda yoxlamaq üçün:

```
cd xr
npm run build
npm run preview:phone
```

`dev` rejimində oflayn saxlama işləmir, yalnız yığılmış versiyada işləyir.

## Onlayn duel (başqa oyunçuya qarşı)

Qayda mühərriki burada serverdə işləyir: oyunun öz serveri (`ygopro_server`) indi brauzerdən gələn
WebSocket bağlantılarını da eyni portda qəbul edir, ona görə masaüstü oyunçular və brauzer oyunçuları
eyni otağa girə bilir.

1. Serveri işə salın (oyunun qovluğunda): `bin/release/ygopro_server --port 7911`
   (destədə anime kartları varsa `--no-check-deck` əlavə edin).
2. Hər iki oyunçu səhifəni `?online` ilə açır, məsələn `https://.../?online` və ya `?server=192.168.1.5:7911`.
3. Server ünvanını, adı və destəni (nümunə destələr və ya `.ydk` faylı) seçib **Qoşul** basın. Birinci girən
   otağın sahibidir; ikinci oyunçu girəndə duel özü başlayır: daş-qayçı-kağız, sonra kim birinci başlayır.

Qeydlər:
- Səhifə HTTPS ilə açılıbsa, brauzer yalnız `wss://` ünvanına qoşulur; bunun üçün serverin qarşısında TLS
  verən proksi (məsələn nginx və ya Caddy) lazımdır. Yerli şəbəkədə `http://` ilə açılan səhifə `ws://` ilə işləyir.
- Kartın adı və şəkli brauzerdə yalnız `public/data/game.json`-da olan kartlar üçün görünür; qalanları `?`
  kimi görünür (duel düzgün gedir, sadəcə adı yazılmır).
- Masaüstü oyun və brauzer eyni serverdə eyni protokolla oynayır (versiya `0x1362`).

## VR (Meta Quest)

Eyni ünvanı Quest brauzerində açıb **VR-a gir** düyməsinə basın. Kartları nəzarətçinin tətiyi və ya barmaqla
çimdikləyərək (pinch) seçin. Düymələr masanın arxasında üzən paneldədir.
Əl izləmə açıq olanda əllər oynaq nöqtələrində kiçik kürələrlə görünür (heç nə yüklənmir).

## Animasiya, səs və kartı sürükləmək

- **Animasiya:** yeri dəyişən kart yeni zonaya qövslə uçur; çağırılan canavar böyüyüb kiçilir və altında
  halqa açılır (xüsusi çağırışda mavi); hücum edən canavar rəqibə tərəf atılıb geri qayıdır; LP dəyişəndə
  oyunçunun tərəfində qırmızı (zərər) və ya yaşıl (artım) rəqəm yuxarı qalxır.
- **Səs:** 17 qısa səs brauzerdə kodla yaradılır (Web Audio), fayl yükləmir. **Səs: açıq/bağlı** düyməsi
  seçimi yadda saxlayır. Brauzer səsi yalnız ilk toxunuşdan sonra açır.
- **Sürükləmək:** öz kartınızı siçanla, barmaqla, nəzarətçinin tətiyi ilə və ya çimdiklə tutub zonaya
  aparın. Canavar zonasına buraxanda çağırır (**Gizli qoy** açıqdırsa gizli qoyur), sehr/tələ zonasına
  buraxanda aktivləşdirir və ya qoyur, Döyüş fazasında rəqibin canavarına buraxanda ona hücum edir.
  Mühərrik sonra "hansı zona" və ya "hansı hədəf" soruşanda cavabı buraxdığınız yerdən özü verir.
  Sərbəst masada kart sadəcə ora köçür.

## 3D canavarlar (VR və AR)

Üzü açıq canavar kartının üstündə kartın növünə uyğun 3D canavar dayanır (`src/monsters.js`). Modellər növə
uyğundur, kartdakı canavarın surəti deyil:

| Kartın növü | Canavar | Hücum |
|---|---|---|
| Əjdaha, Wyrm | əjdaha | alov püskürür |
| Döyüşçü | cəngavər | qaçıb qılıncla vurur |
| Heyvan-Döyüşçü | barbar | qaçıb balta ilə vurur |
| Sehrbaz | sehrbaz | sehr topu atır |
| Zombi | skelet döyüşçü | tullanıb vurur |
| Maşın | iri robot | əlindəki topdan atəş açır |
| İblis | buynuzlu, dırnaqlı iblis | qaçıb caynaqlarını çəkir |
| Pəri | qanadlı, halqalı pəri | ulduz atır |

"Yalnız kartlar" seçiləndə masada adi kartlar qalır, hücum edən kart irəli əyilir və modellər heç yüklənmir.

Əjdahanın, robotun, iblisin və pərinin rəngi kartın atributuna görə dəyişir. Qalan növlərdə hələlik yalnız kart görünür. Canavar çağırılanda kartdan böyüyür, müdafiə mövqeyində qorunur,
zərbə alanda silkələnir. Masadan gedən hər canavar eyni şəkildə yox olur: ayaqdan başa işığa çevrilib dağılır
(`vanishing()`, `src/monsters.js`), ona görə yeni modelə ayrıca yoxolma animasiyası lazım deyil. Kompüterin ardıcıl hücumları bir-bir göstərilir. Səviyyə artdıqca
canavar böyük olur. Fayllar yalnız VR və ya AR-da, kart masaya gələndə yüklənir (hər biri 0,35 MB-dan az).
Müəlliflər və lisenziyalar: `public/monsters/README.md`. Yeni canavar üçün: `tools/monsters/`.

## Parametrlər

- `?lang=az|ru|tr|en` — dil (standart: brauzerin dili, yoxdursa az)
- `?avatar=o,h,f,e,g,x,d,s` — personaj, `system.conf`-dakı `avatar =` dəyəri ilə eyni format
- `?arena=ice` — arena (`colosseum`, `volcano`, `ice`, `islands`, `neon`), VR-da menyudakı seçimdən üstündür
- `?seed=123` — eyni qarışdırma
- `?opp=human` — kompüter yerinə iki nəfər bir cihazda növbə ilə oynayır
- `?mode=free` — qaydasız sərbəst masa: kartları əl ilə çəkir, qoyur və köçürürsünüz
- `?online` və ya `?server=host:port&name=Ad` — serverdə başqa oyunçuya qarşı onlayn duel

Başqa destələr üçün: `python3 tools/export_data.py birinci.ydk ikinci.ydk`, sonra `npx vite`.
Bu həm kart məlumatını, həm də mühərrikin lazım olan Lua skriptlərini (`public/data/core.json`) çıxarır.

## Sınaqlar

```
npm test
npm run build && npm run test:browser   # 3D canavarlar Chrome-da: VR, əsl duel, AR
```

Mühərrik yığılıbsa, sınaqlar həqiqi duel də oynayır: iki kompüter oyunçusu üç duel oynayır və skript xətası
olmadığı yoxlanır.

Onlayn duelin tam sınağı (iki brauzer oyunçusu serverdə duel oynayır, CI-də də işləyir):

```
YGOPRO_SERVER=bin/release/ygopro_server YGOPRO_TEST_DECK=xr/public/data/game.json \
  YGOPRO_SERVER_ARGS="--no-check-deck --lp 8000" node --test xr/test/online.e2e.test.js
```
