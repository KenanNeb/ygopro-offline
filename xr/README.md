# YGOPro XR (prototip)

Oyunun VR (Meta Quest, PC VR) və telefonla AR versiyası. Brauzerdə WebXR və three.js ilə işləyir,
kart bazası (`cards.cdb`, `locales/*/cards.cdb`) və personaj şəkilləri (`textures/avatar/`) əsas oyundan götürülür.

Bu prototipdə duel qaydası yoxdur: kartları əl ilə çəkir, qoyur, çevirir və köçürürsünüz, real stoldakı kimi.
Həqiqi duel nüvəsi (ocgcore) WebAssembly ilə növbəti mərhələdə qoşulacaq.

## İşə salmaq

Node.js 20+ və Python 3 lazımdır.

```
cd xr
npm install
npm run dev
```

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

## VR (Meta Quest)

Eyni ünvanı Quest brauzerində açıb **VR-a gir** düyməsinə basın. Kartları nəzarətçinin tətiyi və ya barmaqla
çimdikləyərək (pinch) seçin. Düymələr masanın arxasında üzən paneldədir.

## Parametrlər

- `?lang=az|ru|tr|en` — dil (standart: brauzerin dili, yoxdursa az)
- `?avatar=o,h,f,e,g,x,d,s` — personaj, `system.conf`-dakı `avatar =` dəyəri ilə eyni format
- `?seed=123` — eyni qarışdırma

Başqa destələr üçün: `python3 tools/export_data.py birinci.ydk ikinci.ydk`, sonra `npx vite`.

## Sınaqlar

```
npm test
```
