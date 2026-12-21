# Features

Point Tracker keeps score for in-person games. Everything is stored on the device.

## Terms

- **Game**: a kind of game, such as "Hearts". Names are unique, ignoring case.
- **Match**: one play-through of a game, with a fixed set of players in a chosen order.
- **Player**: a person who has played at least one match. Players are shared across all games.

## Screens

1. **Games** (home): every game, alphabetically, with its match count. Add a game from the toolbar.
2. **Matches**: one game's match history, newest first, showing players, rounds played, and who is leading. Start a new match from the toolbar.
3. **New match** (sheet): choose players from everyone who has played before, or type new names. The selection order becomes the column order. Typing a name that matches a previous player (ignoring case) selects that player instead of creating a duplicate. New players are only saved when the match starts, so cancelling leaves nothing behind.
4. **Match**: the score grid. One column per player, one row per round, and a totals row directly under the last round with the leader highlighted. The totals scroll with the grid rather than staying fixed to the bottom of the screen. A match starts with one empty round. Nobody is highlighted when everyone is tied.

## Score entry

- Scores are whole numbers, optionally negative, up to six digits. A blank cell means no score and counts as 0 in totals.
- Each keystroke is saved immediately and totals update live. When a cell loses focus it shows the saved value: input is normalized ("007" becomes "7") and unfinished input (a lone "-") is discarded.
- Cells use the number pad. A bar above it adds "−" (toggles the sign) and "Next", since the number pad has neither a minus nor a Return key.
- **Next moves focus to the next cell and the keyboard stays up.** No hide-and-reshow, no jumpiness. Order is left to right across a round, then the first player of the next round. Pressing Next in the last cell of the last round adds a new round. This is the most important interaction in the app; `iosApp/iosAppUITests/ScoreEntryUITests.swift` covers it.
- "Add Round" adds an empty round manually. "Done" in the toolbar dismisses the keyboard.

## Not yet supported

Deleting or renaming games, players, or matches; reordering players after a match starts; Android.
