# Anime character Decks

`deck/Anime - <Series>/` holds the Decks characters used, one `.ydk` per Deck:

- `<Character> - <Arc> - <Deck>.ydk` — Decks played in the anime
- `[Movie] …`, `[Manga] …`, `[Video game] …`, `[Event] …` — Decks from the movies, manga, video games and exhibition events

Lists come from the "<Character>'s Decks" pages on Yugipedia (https://yugipedia.com, text under CC BY-SA 4.0).
Anime Decks show only the cards seen on screen, so most have fewer than 40 cards; host with "Don't check deck".

- `anime_characters.json` — characters per series, with role (Hero, Rival, Friend, Villain)
- `anime_index.json` — every Deck: series, character, role, source, file, card counts
- `anime_missing.txt` — cards that have no match in our databases (mostly cards that never became real cards)

Rebuild: `python3 tools/decks/fetch_anime_decks.py decks/anime_characters.json .`
