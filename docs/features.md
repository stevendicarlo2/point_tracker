# Features

Point Tracker keeps score for in-person games. Everything is stored on the device.

## Terms

- **Game**: a kind of game, such as "Hearts". Names are unique, ignoring case.
- **Match**: one play-through of a game, with a fixed set of players in a chosen order.
- **Player**: a person who has played at least one match. Players are shared across all games.
- **Player color**: each player gets a color from a fixed palette of 10 when first saved: the color fewest players have (lowest palette position on ties). It stays with them across every game and match, and shows next to their name everywhere. Players saved before colors existed get one on first load. With more than 10 players, two people in the same match can share a color. Anyone can pick their own color, any color at all, on the Players tab; it replaces the assigned one everywhere, and swiping their row offers "Default Color" to go back.

## Screens

The app has two tabs, **Games** and **Players**. The tab bar is hidden on the match screen (grid and scoreboard) so the game has the whole screen.

Wherever players are listed for picking (new match, adding mid-match) or on the Players tab, those who have played the most matches across all games come first, then alphabetical order breaks ties.

1. **Games** (home): every game, alphabetically, with its match count. Add a game from the toolbar.
2. **Matches**: one game's match history, newest first, showing players, rounds played, and who is leading. Start a new match from the toolbar.
3. **New match** (sheet): check players in "All Players": everyone who has played before, plus names typed during this setup. Typing a name that matches a previous player (ignoring case) checks that player instead of creating a duplicate. Typed names stay in the list when unchecked so they can be checked again; they are only saved when the match starts, so cancelling leaves nothing behind. Checked players appear above in column order (a newly checked player goes last); drag a handle to reorder. Unchecking is the only way to remove a player, so there are no delete buttons.

   "All Players" stays still while players are checked and unchecked. While everything fits on screen, it is pinned to the bottom and the checked list grows into the empty space above it. Once the content is taller than the screen, the sheet scrolls by however much the checked list grew or shrank.
4. **Match**: the score grid. One column per player, one row per round. A totals row (leader highlighted) and "Add Round" are pinned to the bottom of the screen, above the keyboard when it's up, so they are always visible. A match starts with one empty round. Nobody is highlighted when everyone is tied. Columns share the screen width but are never narrower than 80 points; with more players the grid scrolls freely in any direction, including diagonally, and the player names and totals stay in line with their columns. Moving to a cell off screen scrolls it into view. Each column is tinted with the player's color.
5. **Scoreboard** (match turned sideways): a display for everyone at the table. A tile per player in their color, showing rank, total in large type, and name. Tiles are ordered highest total first, reading left to right then top to bottom, wrapped into however many rows makes them largest (a short last row is centred); tied players share a rank (1, 1, 3) and the sole leader gets a crown. No round scores or input. The navigation bar and status bar are hidden and the screen stays awake. Turning back upright returns to the grid. It needs rotation lock off.
6. **Players** (tab): everyone who has played, with their match count and a color swatch that opens the system color picker.

## Players during a match

- **Rearrange**: touch and hold a player's name, then drag sideways. The whole column, including scores and total, moves with it. Starting a drag ends score entry. Holding the column near the left or right edge of the grid scrolls the grid that way, faster nearer the edge, so a column can be carried to a spot off screen.
- **Add**: "Add Player" in the toolbar picks a previous player or a new name. They get a new last column with no score in earlier rounds. Someone already in the match can't be added twice.

## Score entry

- Scores are whole numbers, optionally negative, up to six digits. A blank cell means no score and counts as 0 in totals.
- Each keystroke is saved immediately and totals update live. When a cell loses focus it shows the saved value: input is normalized ("007" becomes "7") and unfinished input (a lone "-") is discarded.
- Cells use the number pad. A bar above it adds "−" (toggles the sign) and "Next", since the number pad has neither a minus nor a Return key.
- **Next moves focus to the next cell and the keyboard stays up.** No hide-and-reshow, no jumpiness. Order is left to right across a round, then the first player of the next round. Pressing Next in the last cell of the last round adds a new round. This is the most important interaction in the app; `iosApp/iosAppUITests/ScoreEntryUITests.swift` covers it.
- "Add Round" adds an empty round manually. "Done" in the toolbar dismisses the keyboard.

## Not yet supported

Deleting or renaming games, players, or matches; removing a player from a match in progress; Android.
