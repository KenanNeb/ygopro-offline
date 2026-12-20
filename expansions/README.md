# Anime cards

- `anime.cdb` — card data from Project Ignis BabelCDB `cards-unofficial.cdb`.
- `script/` — card scripts from Project Ignis CardScripts `unofficial/`, converted by
  `tools/edopro_compat/build_bundle.py` to run in our engine (separate Lua environment, see
  `script/procedure.lua` "EDOPRO BUNDLE").
- Source: https://github.com/ProjectIgnis/CardScripts and https://github.com/ProjectIgnis/BabelCDB
- License of these scripts: GNU AGPL v3 (`ANIME-SCRIPTS-LICENSE.txt`).
- IDs that collided with TDOANE cards were moved to 650000000+ (42 cards).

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
  and the December 2026 Egyptian God support (Project Ignis pre-release, Anime pool only until printed):
  "The Three Skyblaster Musketeers of Summoning God", "Counterattack Hand", "Lightning Blast" (Slifer) and
  "Obelisk the Tormentor, the Pharaoh's Memory"
- custom: Egyptian God support proposed by TeamSamuraiX1 (IDs 260000101-260000106, scripts in
  `tools/edopro_compat/custom/`)

Rebuild (after `build_bundle.py`):
```
python3 tools/edopro_compat/add_cards.py <CardScripts> <BabelCDB dir> .
```
