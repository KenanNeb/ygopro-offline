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

# Community Decks

`deck/Community - <format>/` holds the 100 most popular Decks of each format on YGOPRODeck
(Anime, Tournament Meta, Meta, Non-Meta, Fun and Casual). Each file names its author and links the
original Deck page; the Decks belong to their authors.

- `community_index.tsv` — folder, Deck, author, views, cards left out
- `community_missing.txt` — cards our databases do not have (left out of the file); Decks missing more
  than 5 cards are skipped

Rebuild: `python3 tools/decks/fetch_community_decks.py . --per-format 100`
