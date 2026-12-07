# 3D personajlar (Kai Valen, Nyra Vex) — İcra Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Duel ekranında hər oyunçunun seçdiyi personaj sahənin yanında dayanma animasiyası oynasın, hücum elan edəndə hücum animasiyası etsin.

**Architecture:** Modellər Higgsfield ilə (konsept şəkli → image-to-3D → rig + animasiyalar) GLB kimi hazırlanır; headless Blender onları sabit kameradan şəffaf kadrlara render edib sprite sheet yığır. Oyunda `CharacterView` kadrları vaxta görə seçib duel ekranına 2D çəkir; seçim yeni `CTOS_CHARACTER`/`STOC_CHARACTER` paketləri ilə rəqibə ötürülür.

**Tech Stack:** Higgsfield MCP (generate_image, generate_3d, animation_actions), Blender 4.0 (apt, headless, Python), Python 3 + Pillow, C++/Irrlicht, pytest.

**Spec:** `docs/superpowers/specs/2026-12-07-3d-characters-design.md`

## Global Constraints
- Personaj ID-ləri: `kai` = 1 (Kai Valen), `nyra` = 2 (Nyra Vex), 0 = yox.
- Kadr: 320×400, 24 fps; dayanma 48 kadr (dövrü), hücum ~29 kadr (birdəfəlik). Şəffaf fon.
- Ekran yerləri (1024×640 əsas, `Resize()` ilə): sən `(305, 430)–(465, 640)`, rəqib `(850, 45)–(1010, 245)`; rəqib kadrları üfüqi güzgü.
- Fayllar: `characters/<id>/idle.png`, `characters/<id>/attack.png`, `characters/<id>/character.conf`; mənbə `assets/characters/<id>/`.
- Kredit xərcləyən hər Higgsfield addımından əvvəl `get_cost:true` ilə qiymət istifadəçiyə göstərilir və təsdiq gözlənilir.
- Personaj faylı yoxdursa və ya xarabdırsa oyun dayanmır — personaj sadəcə görünmür.
- Köhnə klient/server bilinməyən paketi nəzərə almır (yoxlanılıb: hər iki `switch`-də `default` yoxdur) — `PRO_VERSION` dəyişmir.

## Review Focus
1. Personaj qovluğu yoxdur və ya `character.conf` səhvdir → oyun açılır, personaj görünmür, xəta mesajı `error.log`-a. → Task 4 testi.
2. Ard-arda iki hücum (birinci hücum animasiyası bitmədən) → animasiya yenidən başlayır, dayanmaya düzgün qayıdır. → Task 4 testi.
3. Rəqib personaj seçmədən (və ya köhnə klientlə) qoşulur → rəqib tərəfində personaj yoxdur, xəta yox. → Task 6 testi.
4. İzləyici (spectator) otağa girir → hər iki oyunçunun personajını görür. → Task 6 testi.
5. Pəncərə ölçüsü dəyişir → personajlar mütənasib yerdə qalır, kartları örtmür. → Task 5 ekran görüntüsü (iki ölçüdə).

---

### Task 1: Konsept şəkilləri (Higgsfield)

**Files:** Create `assets/characters/kai/concept.png`, `assets/characters/nyra/concept.png`, `assets/characters/<id>/prompts.md`

- [ ] Prompt (hər personaj üçün spec-dəki görünüş + "full body, front view, A-pose, arms slightly away from body, plain light grey background, anime style, original character, no text"). `generate_image` `get_cost:true` → qiyməti istifadəçiyə göstər, təsdiq gözlə.
- [ ] Yarat, nəticəni istifadəçiyə göstər; bəyənməsə prompt-u dəyişib təkrarla (hər dəfə qiymət + təsdiq).
- [ ] Bəyənilən şəkilləri `assets/characters/<id>/concept.png`-ə yüklə, prompt-ları `prompts.md`-yə yaz; commit `assets: Kai Valen and Nyra Vex concept art`.

### Task 2: 3D model, skelet, animasiyalar (Higgsfield)

**Files:** Create `assets/characters/<id>/model.glb`, `idle.glb`, `attack.glb`

**Interfaces:** Produces: GLB faylları, hər biri bir animasiya ilə (`idle.glb`, `attack.glb`), eyni skelet.

- [ ] `models_explore(type:'3d')` → image-to-3D modeli; `generate_3d` (konsept şəkli, `should_texture:true`, rigging) `get_cost:true` → qiymət, təsdiq → yarat.
- [ ] `animation_actions` ilə klip axtar: dayanma ("idle", "breathing", "standing") və hücum (Kai: "point/punch forward"; Nyra: "arm swing/slash"); seçimi istifadəçiyə ad ilə de.
- [ ] `3d_rigging` + `animation_action_id` + `enable_animation:true` (hər klip üçün) — qiymət, təsdiq → yarat.
- [ ] GLB-ləri yüklə (CDN hostu bloklanırsa mühitə əlavə et — get_environment → update_environment); Blender-də açılır və animasiya uzunluğu > 0 (Task 3 skripti `--info` ilə yoxlayır). Commit.

### Task 3: Sprite render aləti (Blender)

**Files:** Create `tools/characters/render_sprites.py` (Blender daxilində işləyir), `tools/characters/build_characters.py` (Blender-i çağırır, sheet yığır), Test: `tools/characters/test_sheets.py`

**Interfaces:**
- Consumes: `assets/characters/<id>/{idle,attack}.glb`
- Produces: `characters/<id>/idle.png`, `attack.png` (kadrlar soldan sağa, bir sıra), `character.conf`:
  ```
  name = Kai Valen
  frame_width = 320
  frame_height = 400
  fps = 24
  idle_frames = 48
  attack_frames = 29
  ```

- [ ] Test yaz `test_sheets.py`: hər `characters/*/character.conf` üçün — `idle.png` ölçüsü `(frame_width*idle_frames, frame_height)`, `attack.png` eyni qayda ilə; künc pikseli alpha = 0 (şəffaf); ortada ən azı bir qeyri-şəffaf piksel; `name` boş deyil.
- [ ] İşlət → FAIL (fayl yoxdur).
- [ ] `apt-get install -y blender`; `render_sprites.py`: GLB import, kamera 3/4 öndən (sağa 30°, yuxarıdan 10°, orthographic, modeli kadrın 90%-i), 3 nöqtəli işıq, `film_transparent`, Eevee; animasiyanı 24 fps-ə yenidən nümunələ; kadr sayını conf-a yaz. `build_characters.py <id>...`: Blender-i `-b -P` ilə çağırır, kadrları Pillow ilə sheet-ə yığır, PNG optimallaşdırır.
- [ ] `python3 tools/characters/build_characters.py kai nyra && pytest tools/characters/test_sheets.py -v` → PASS. Kadrların bir neçəsini birləşdirib istifadəçiyə göstər. Commit.

### Task 4: Animasiya məntiqi + yükləmə (C++)

**Files:** Create `gframe/character_view.h`, `gframe/character_view.cpp`; Test: `tools/tests/character_view_test.cpp` (+ premake/Makefile-sız birbaşa `g++` əmri test faylının başında)

**Interfaces:**
- Produces:
  ```cpp
  namespace ygo {
  // pure: which frame to show; returns -1 when a one-shot animation has finished
  int CharacterFrame(int frames, int fps, uint32_t elapsed_ms, bool loop);
  struct CharacterInfo { std::wstring name; int frame_w, frame_h, fps, idle_frames, attack_frames; };
  bool ParseCharacterConf(const char* text, CharacterInfo* out);   // false on missing/invalid keys
  class CharacterView {
  public:
      bool Load(irr::video::IVideoDriver* driver, int side, uint8_t character_id); // side 0 = you, 1 = opponent
      void Unload(int side);
      void PlayAttack(int side, uint32_t now_ms);
      void Draw(irr::video::IVideoDriver* driver, uint32_t now_ms, const irr::core::recti& you, const irr::core::recti& opp);
  };
  extern const char* CharacterFolder(uint8_t id);  // 1 -> "kai", 2 -> "nyra", else nullptr
  }
  ```

- [ ] Testlər: `CharacterFrame(48,24,0,true)==0`; `(48,24,1000,true)==24`; `(48,24,2000,true)==0` (dövr); `(29,24,1000,false)==24`; `(29,24,1300,false)==-1` (bitdi); `ParseCharacterConf` düzgün mətn → true və dəyərlər; `fps = 0` və ya `idle_frames` yoxdur → false; `CharacterFolder(3)==nullptr`.
- [ ] İşlət → FAIL; implementasiya; → PASS.
- [ ] `CharacterView::Draw`: hücum oynayırsa və `CharacterFrame(... ,false) >= 0` → hücum kadrı, yoxsa dayanma (dövrü, ofset hücumun bitdiyi andan); kadr nisbəti saxlanılır, düzbucaqlının altına (ayaq) yerləşdirilir; side 1 üçün mənbə düzbucaqlı güzgü (`draw2DImage` sol/sağ dəyişdirilmiş UV ilə — Irrlicht-də `drawVertexPrimitiveList` ilə dörd küncdə).
- [ ] `Load` uğursuz olarsa `mainGame->ErrorLog(...)` və personaj göstərilmir (Review Focus 1). Ard-arda `PlayAttack` başlanğıc vaxtını yeniləyir (Review Focus 2) — testə daxil: `PlayAttack(0,1000); PlayAttack(0,1500)` sonra 1600 ms-də hücum kadrı = `CharacterFrame(29,24,100,false)`.
- [ ] Commit.

### Task 5: Oyuna qoşmaq (seçim, çəkmə, hücum)

**Files:** Modify `gframe/game.h`, `gframe/game.cpp` (otaqda `cbCharacterSelect`, `gameConf.character`, conf oxu/yaz, Resize), `gframe/drawing.cpp` (`DrawCards(); DrawMisc();`-dən sonra `characterView.Draw(...)`), `gframe/duelclient.cpp` (`case MSG_ATTACK:` → `characterView.PlayAttack(mainGame->LocalPlayer(attacker_controller), now)`; duel başlayanda öz personajını yüklə, duel bitəndə `Unload`), `strings.conf` (`!system 1810 Character:`, `1811 None`, `1812 Kai Valen`, `1813 Nyra Vex`), `premake5.lua`-da yeni fayl avtomatik (gframe/*.cpp).

- [ ] Otaqda deste seçiminin altında `Character:` siyahısı (None / Kai Valen / Nyra Vex), seçim `system.conf`-da `character = 1` kimi qalır.
- [ ] Build; tapmaca duelində (`./ygopro -s QB003.lua`, `character = 1`) ekran görüntüsü: personaj sol aşağıda, kartları örtmür; pəncərə 1280×800 və 1024×640 ölçüdə (Review Focus 5).
- [ ] Hücum: tapmacada hücum elan et (xdotool) → 0.5 san sonra ekran görüntüsündə hücum kadrı (dayanma kadrından fərqli). Commit.

### Task 6: Şəbəkə — rəqibin personajı

**Files:** Modify `gframe/network.h` (`#define CTOS_CHARACTER 0x31`, `#define STOC_CHARACTER 0x31`, `struct STOC_Character { uint8_t pos; uint8_t id; }`), `gframe/netserver.cpp` (case `CTOS_CHARACTER` → `dp->game->SetCharacter(dp, id)`), `gframe/network.h` `DuelMode::SetCharacter(DuelPlayer*, uint8_t)` virtual (boş default), `gframe/single_duel.cpp/.h`, `gframe/tag_duel.cpp/.h` (pos üzrə saxla, bütün oyunçu və izləyicilərə `STOC_CHARACTER` göndər; yeni gələn oyunçu/izləyiciyə mövcud seçimləri göndər), `gframe/duelclient.cpp` (`STOC_CHARACTER` → pos → side, `characterView.Load`; otağa girəndə `CTOS_CHARACTER` göndər), Test: `tools/tests/test_character.py`, `tools/tests/ygo_client.py` (`send_character(id)`).

- [ ] Testlər (`ygopro_server` ilə): A host, B qoşulur; A `CTOS_CHARACTER 1` → B `STOC_CHARACTER(pos=0,id=1)` alır; izləyici C sonra girir → C həm `(0,1)` alır (Review Focus 4); B heç göndərmir → heç kim `(1, x)` almır, duel başlayır (Review Focus 3); `id=9` (naməlum) → server 0 kimi saxlayır.
- [ ] İşlət → FAIL; implementasiya; → PASS; mövcud `tools/tests` testləri də PASS.
- [ ] Commit.

### Task 7: Paket

**Files:** Modify `.github/workflows/build.yml` (paketə `characters` qovluğu), `dist-files/README-AZ.txt` (personaj seçimi bir sətir).

- [ ] Push; CI yaşıl; artefakt ölçüsü qeyd olunur. Commit.
