# New printed cards

`new_cards.py` compares the game with the cards Konami has printed and adds the missing ones. Announced
cards wait until their set is out: a card counts as printed once it has both a passcode and a Konami ID in
[yaml-yugi](https://github.com/DawnbrandBots/yaml-yugi).

| What | Where |
| --- | --- |
| Card data, button texts, old IDs (`renames`) | `expansions/konami.cdb` |
| Scripts | `expansions/script/c<ID>.lua` |
| English texts to translate | `tools/i18n/source_konami.jsonl` |
| Facts checked by hand | `tools/new_cards/overrides.json` |

## Once a day

```
W=~/new_cards_work        # outside the repository, about 700 MB
python3 tools/new_cards/new_cards.py fetch $W
python3 tools/new_cards/new_cards.py report $W
```

Nothing missing: done. Otherwise, on a new branch:

1. `new_cards.py add $W all` (or only some sets or IDs), then `new_cards.py refresh $W`. A card with no
   script in any source is named and left out.
2. Check the scripts and play the cards:
   ```
   g++ -O2 -std=c++17 -o script_check tools/script_check/script_check.cpp bin/release/libocgcore.a bin/release/liblua.a -Ilua/src -lsqlite3
   ./script_check --data cards.cdb expansions/konami.cdb expansions/script script
   g++ -O2 -std=c++17 -o new_cards_test tools/tests/new_cards_test.cpp gframe/duel_ai.cpp bin/release/libocgcore.a bin/release/liblua.a -Ilua/src -lsqlite3
   ./new_cards_test 5 --list <new IDs>
   ```
   A card the computer never uses gets a prepared duel in the `Setup` table of `new_cards_test.cpp`.
   Test unusual effects there too.
3. Translate. `python3 tools/i18n/next_batch.py <lang>` lists the texts without a translation; they go to
   `tools/i18n/<lang>/*.jsonl`, new button texts to `tools/i18n/prompts/<lang>.jsonl` (az, tr and ru).
   Card names stay in English. Then `python3 tools/i18n/build_locale.py <lang>` for each language, and
   `python3 -m pytest tools/tests/test_prompt_texts.py tools/i18n`.
4. One pull request with everything above.

## Things to know

- **Where a script comes from.** Fluorohydride's scripts are made for our engine and are used first. A card
  too new for them gets Project Ignis's script, converted like the anime cards'. `refresh` puts our engine's
  own script in its place once there is one; its button texts then have to be translated again.
- **Archetype numbers.** Project Ignis numbers most archetypes since 2020 differently from our databases.
  `native_archetypes` changes them in converted scripts by comparing the member cards.
- **Old IDs.** Cards that were in the game under a temporary ID before they were printed are in
  `overrides.json` under `temporary`. The `renames` table keeps saved decks working, in the game and in VR/AR.
- **Lists of cards.** Some Project Ignis scripts ask which cards mention something, which our card data does
  not say; see `SCRIPT_FIXES` in `new_cards.py`.
- **Cards printed without a passcode** (like the Egyptian Gods) are listed apart by `report`: add their ID in the
  card data to `printed` in `overrides.json`. If another card has that ID here, give the new one another in `our_id`.
- **Pictures** come from the server under the card's ID. A card that moved from a temporary ID keeps the picture of
  that one until the server has the official one (`tools/card_images/fetch_card_images.py`).
- **Printed names.** Cards the game got before their English print have a translated name. `refresh` gives them
  the printed one (`rename_cards`), in every text and translation that names them too. Archetypes and names that
  only stand in texts are in `overrides.json` under `names`, mistakes of the list under `printed_name`.
- **The common script library** (`script/utility.lua`, `procedure.lua`, `constant.lua`) must be as new as the
  scripts. When a new script calls a function it does not have, merge the newest one of
  Fluorohydride/ygopro-scripts into ours: our own parts are the EDOPro bundle at the end of `procedure.lua`
  and the lines marked with it.
- **Our own fixes in `script/`** that a sync with Fluorohydride/ygopro-scripts has to keep: `c86758746.lua` (Amazoness
  Secret Arts: the limit of 1 material from the Extra Deck, marked `--ours`).
