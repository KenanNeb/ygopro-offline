# Anime cards

- `anime.cdb` — card data from Project Ignis BabelCDB `cards-unofficial.cdb`.
- `script/` — card scripts from Project Ignis CardScripts `unofficial/`, converted by
  `tools/edopro_compat/build_bundle.py` to run in our engine (separate Lua environment, see
  `script/procedure.lua` "EDOPRO BUNDLE").
- Source: https://github.com/ProjectIgnis/CardScripts and https://github.com/ProjectIgnis/BabelCDB
- License of these scripts: GNU AGPL v3 (`ANIME-SCRIPTS-LICENSE.txt`).
- IDs that collided with TDOANE cards were moved to 650000000+ (42 cards).
- The "(Pre-Errata)" cards' scripts come from CardScripts `pre-errata/` (two from `official/`), and
  `unofficial/proc_unofficial.lua` (Armor, Plus/Minus, rank-up checks, ...) is in the bundle too. The
  database's helper entries with no card type get an empty `initial_effect`. Check that every card loads:
  `tools/script_check/script_check --data cards.cdb expansions/anime.cdb expansions/script script`
- 18 "(Pre-Errata)" cards have an ID within 20 of the card they are a version of, so the game treats them
  as alternative artworks: they play with the current card's script, not with their own.
- The words on the cards' buttons and questions are lines `str1`..`str16` of the `texts` table. EDOPro counts
  them another way than our engine, so `build_bundle.py` changes `aux.Stringid` in the libraries, and
  `tools/edopro_compat/prompt_texts.py` repairs the ones Project Ignis left empty or pointing at old card
  codes (`prompt_texts.json`). An effect that still has no words shows the card's name and a number.

Rebuild:
```
python3 tools/edopro_compat/build_bundle.py <CardScripts> . <BabelCDB>/cards-unofficial.cdb
```

# Rush Duel cards

- `rush.cdb` — Project Ignis BabelCDB `cards-rush.cdb` (IDs 160 000 000+). `ot`: 0x200 Rush, 0x400 Legend.
- Their scripts (`script/c160*.lua`) come from CardScripts `rush/`, converted the same way.
- They are only allowed in the card pool "Rush", which starts the duel with Rush Duel rules (`DUEL_RUSH`).

Rebuild (after `build_bundle.py`):
```
python3 tools/edopro_compat/build_rush.py <CardScripts> <BabelCDB>/cards-rush.cdb .
```

# Extra cards in the Anime pool

`tools/edopro_compat/add_cards.py` adds the cards listed in `tools/edopro_compat/extra_cards.json`
to `anime.cdb` (ot=4, card pool "Anime"); cards that `cards.cdb` already has are skipped.
Official cards that Konami has printed also keep their OCG/TCG marks, so they are legal in the OCG, TCG
and OCG/TCG card pools as well, as printed.
- official: Clown Crew (13, printed: 12 in the OCG and TCG, "Clown Crew Cappello" in the OCG only) and the
  Sun God cards from "Immortal Phoenix" (Project Ignis pre-release IMPH, Anime pool only until printed),
  and the December 2026 Egyptian God support (Project Ignis pre-release IDs, official OCG text), legal in
  the OCG pool as Konami printed them in the OCG (`printed_ot` in `extra_cards.json`):
  "Obelisk the Tormentor, the Pharaoh's Memory" (MVB1-JP001, DSOD 10th Anniversary Movie Box, 2026-12-19),
  "The Three Skyblaster Musketeers of Summoning God" (VJMP-JP300, V Jump February 2027, 2026-12-21),
  "Counterattack Hand" and "Lightning Blast" (VP26-JP005/006, "The God of Osiris Pack", 2026-12-28)
- official, with a script of our own Lua API in `tools/edopro_compat/custom/`: "The Great Gallant Bandit"
  (24203749, BETB-JP027 / BETB-EN027, "Beyond the Brave"), legal in the OCG and TCG pools. The script is
  https://github.com/Fluorohydride/ygopro-scripts `c24203749.lua` as it is. Project Ignis's script picks the
  Tributes in the target of a summon procedure, which our engine never calls (it would Summon with none).
- custom: Egyptian God support proposed by TeamSamuraiX1 (IDs 260000101-260000106, scripts in
  `tools/edopro_compat/custom/`)

Rebuild (after `build_bundle.py`):
```
python3 tools/edopro_compat/add_cards.py <CardScripts> <BabelCDB dir> . [only these card IDs ...]
```
