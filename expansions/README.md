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
