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
