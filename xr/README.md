# YGOPro XR (prototip)

Oyunun VR (Meta Quest, PC VR) və telefonla AR versiyası. Brauzerdə WebXR və three.js ilə işləyir,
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

## iPhone tətbiqi (ARKit)

iPhone-da Safari WebXR açmır, ona görə `ios/` qovluğunda ayrıca tətbiq var. Oyunun eyni veb versiyası
(qayda mühərriki də daxil) tətbiqin içində internetsiz işləyir, kameranı və stol tanımanı isə ARKit
edir: səhifə kameranın şəklinin üstündə şəffaf açılır və masanı ARKit-in lövbərinə bağlayır.

Lazım olanlar: Mac, Xcode və [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

1. Qayda mühərrikini qurun (`core/build.sh`, yuxarıda), sonra `cd xr && npm run ios`. Bu, veb versiyanı
   yığır, `ios/web` qovluğuna köçürür və `ios/YGOProXR.xcodeproj` faylını yaradır.
2. `ios/YGOProXR.xcodeproj` faylını Xcode-da açın, **Signing & Capabilities** bölməsində öz Apple
   hesabınızı (Team) seçin, lazım olsa Bundle Identifier-i dəyişin.
3. iPhone-u kabellə qoşun və **Run** basın. Telefonda **AR-ı aç**, kameraya icazə verin, sarı halqa düz
   səthdə görünəndə toxunun. **Kameranı bağla** düyməsi adi 3D masaya qaytarır.

Pulsuz Apple hesabı ilə tətbiq öz iPhone-unuza 7 günlük qoyulur, sonra yenidən Xcode-dan qoymaq lazımdır.
TestFlight və App Store üçün Apple Developer Program (ildə 99 dollar) lazımdır. CI tətbiqi hər dəfə Mac
maşınında yığır və iPhone simulyatorunda testlərini işlədir; testlərdən biri duel səhifəsini WebKit-də açıb
qayda mühərrikinin kartları payladığını yoxlayır. Simulyatorda kamera olmadığından AR orada sınanmır.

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

## Parametrlər

- `?lang=az|ru|tr|en` — dil (standart: brauzerin dili, yoxdursa az)
- `?avatar=o,h,f,e,g,x,d,s` — personaj, `system.conf`-dakı `avatar =` dəyəri ilə eyni format
- `?seed=123` — eyni qarışdırma
- `?opp=human` — kompüter yerinə iki nəfər bir cihazda növbə ilə oynayır
- `?mode=free` — qaydasız sərbəst masa: kartları əl ilə çəkir, qoyur və köçürürsünüz
- `?online` və ya `?server=host:port&name=Ad` — serverdə başqa oyunçuya qarşı onlayn duel

Başqa destələr üçün: `python3 tools/export_data.py birinci.ydk ikinci.ydk`, sonra `npx vite`.
Bu həm kart məlumatını, həm də mühərrikin lazım olan Lua skriptlərini (`public/data/core.json`) çıxarır.

## Sınaqlar

```
npm test
```

Mühərrik yığılıbsa, sınaqlar həqiqi duel də oynayır: iki kompüter oyunçusu üç duel oynayır və skript xətası
olmadığı yoxlanır.

Onlayn duelin tam sınağı (iki brauzer oyunçusu serverdə duel oynayır, CI-də də işləyir):

```
YGOPRO_SERVER=bin/release/ygopro_server YGOPRO_TEST_DECK=xr/public/data/game.json \
  YGOPRO_SERVER_ARGS="--no-check-deck --lp 8000" node --test xr/test/online.e2e.test.js
```
