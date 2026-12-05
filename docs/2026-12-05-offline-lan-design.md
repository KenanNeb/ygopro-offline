# YGOPRO TDOANE — öz oflayn versiyamız + öz LAN hosting (Mərhələ 1)

## Niyə
Oyunu Kaiba-Corporation serverlərindən asılı olmadan oynamaq: bir nəfər öz kompüterində
host olur, digərləri ona qoşulur (Half-Life / Counter-Strike "listen server" kimi).
Sonrakı mərhələlər (fan kartlar, 3D orijinal personajlar) bu bazanın üstündə qurulacaq.

## Məqsədlər
- Öz kompüterində bir düymə ilə **Host**: oyun sənin PC-ndə server açır (port 7911, dəyişdirilə bilər).
- **Qoşul**: IP (və port) yazıb qoşulmaq — internetdə (port açılıbsa və ya Radmin/ZeroTier ilə).
- **LAN siyahısı**: eyni şəbəkədəki açıq oyunlar avtomatik görünür.
- Sadə 1v1 host + guest; izləyicilər (spectator) də qoşula bilər.
- TDOANE-nin bütün kartları, skriptləri, skinləri, səsləri saxlanılır.

## Məqsəd olmayanlar (bu mərhələdə)
- Onlayn hesab, mağaza, turnir, reytinq — çıxarılır.
- Fan kartlar və 3D personajlar — növbəti mərhələlər.

## Qəbul edilməz (anti-goals)
- Kaiba-Corporation (və ya hər hansı kənar) serverinə heç bir bağlantı.
- Rəsmi Yu-Gi-Oh personajlarının model/görünüşü.

## Yanaşmalar
- **A (seçildi):** orijinal açıq YGOPRO C++ kodu (Fluorohydride/ygopro + ygopro-core) + TDOANE datası.
  Tam yığıla bilir, LAN host/join içindədir, 3D əlavə etmək mümkündür.
- B: TDOANE-nin hazır YGOPRO.exe-si + yalnız launcher dəyişikliyi — 3D mümkün olmadığına görə rədd edildi.
- Native YGOPRO.exe-ni decompile edib yenidən yığmaq — yığıla bilən kod vermir, rədd edildi.

## Mənim qərarlarım (düzəldə bilərsən)
- **Launcher yoxdur** bu mərhələdə: oyun birbaşa öz menyusu ilə açılır (Host / Qoşul / LAN /
  Tək oyunçu / Deste / Replay). Onlayn launcher-in demək olar ki, hamısı serverə bağlıdır.
- Menyuda "LAN Mode" daha görünən və sadə edilir: "Host Game" və "Join by IP" düymələri,
  son IP yadda qalır, host-a öz IP-si göstərilir (guest-ə deməsi üçün).
- **Ayrıca server (host oynamadan)**: Mərhələ 1b — eyni server kodundan pəncərəsiz
  `YGOPRO_Server.exe` (oyunlar yaradılır, hamı qoşulur).
- Windows `.exe` GitHub Actions-da (premake5 + MSVC) avtomatik yığılır; şəbəkəni burada
  Linux versiyası ilə iki nüsxə arasında (host + join) sınayıram.
- TDOANE-nin C++ əlavələri: yığdıqdan sonra oyunu müqayisə edib vacib olanları siyahı
  halında sənə təqdim edirəm, hansını yenidən yazacağımızı sən seçirsən.

## Lazım olan
- Kod saxlanacaq GitHub repo (gizli ola bilər).
