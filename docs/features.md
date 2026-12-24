# Features

Point Tracker keeps score for in-person games. Everything is stored on the device.

## Terms

- **Game**: a kind of game, such as "Hearts". Names are unique, ignoring case.
- **Match**: one play-through of a game, with a fixed set of players in a chosen order.
- **Player**: a person who has played a match or was added on the Players tab. Players are shared across all games. Each has a permanent id, and matches refer to players by id, so renaming someone keeps their history. Names are unique, ignoring case, including among deleted players. See [Name conflicts](#name-conflicts).
- **Player color**: each player gets a color from a fixed palette of 50 as soon as their name is typed in a new match (or they are added on the Players tab): the color fewest players have, counting names already typed in that setup (lowest palette position on ties). They are saved with it when the match starts. It stays with them across every game and match, and shows next to their name everywhere. Players saved before colors existed get one on first load. The original 10 colors keep their places. The expanded palette includes warmer shades, walnut brown, and two grays chosen to stand out on light and dark backgrounds. With more than 50 players, two people in the same match can share a color. Anyone can pick their own color on the Players tab; it replaces the assigned one everywhere.

## Screens

The app has two tabs, **Games** and **Players**. The tab bar is hidden on the match screen (grid and scoreboard) so the game has the whole screen.

Wherever players are listed for picking (new match, adding mid-match) or on the Players tab, those who have played the most matches across all games come first, then alphabetical order breaks ties.

1. **Games** (home): every game, alphabetically, with how many matches have been played ("3 matches played"). Adding a game from the toolbar opens its match list automatically.
2. **Matches**: one game's match history, newest first. Each row shows the short date and time it started (for example "12/21/26 1:57 PM"), its players in column order, each with a dot in their color (up to four; with more, the first three and "+N more"), rounds played, and who is leading, also with color dots. Start a new match from the toolbar.
3. **New match** (sheet): check players in "All Players": everyone who has played before, plus names typed during this setup. Typing a name that belongs to a saved player opens the [name conflict](#name-conflicts) sheet rather than picking that player silently; retyping a name already typed in this setup just checks it again. Typed names stay in the list when unchecked so they can be checked again; they are only saved when the match starts, so cancelling leaves nothing behind. A newly typed player shows their color right away. Each selected player's row starts with a color picker: a saved player's new color applies right away, everywhere, as on the Players tab; a new player is saved with it when the match starts. Return adds the typed name and keeps the keyboard up for the next one; Return on an empty field closes it. While typing, up to five players whose names contain the text (ignoring case) and who aren't checked yet appear below the field, most matches played first; tapping one checks them and clears the field. A search field at the top of "All Players" narrows that list by any part of a name. Checked players appear above in column order (a newly checked player goes last); drag a handle to reorder. Remove a selected player with the × in their row, or by unchecking them.

   "All Players" stays still while players are checked and unchecked. While everything fits on screen, it is pinned to the bottom and the checked list grows into the empty space above it. Once the content is taller than the screen, the sheet scrolls by however much the checked list grew or shrank. Use Cancel to leave without starting; swiping down doesn't dismiss the sheet.
4. **Match**: the score grid. One column per player, one row per round. The totals row (leader highlighted) and Add Round sit below the last round and scroll with the grid. While entering scores, Add Round moves onto the keyboard bar. A match starts with one empty round. From the toolbar, "New Match with Same Players" asks for confirmation, then starts a fresh match under the same game with the current players, colors, and column order. The original match stays in history. Nobody is highlighted when everyone is tied. Columns share the screen width but are never narrower than 80 points; with more players the grid scrolls freely in any direction, including diagonally, and the player names and totals stay in line with their columns. Moving to a cell off screen scrolls it into view. Each column is tinted with the player's color, and the focus outline and text cursor in a cell use it too.
5. **Scoreboard** (match turned sideways): a display for everyone at the table. A tile per player in their color, showing total in large type, name, and in the corner the latest round that player has played (a dash before their first). A round counts as played when the player has a score in it, including an explicit 0; a blank cell means they sat it out. Tiles are ordered highest total first, reading left to right then top to bottom, wrapped into however many rows makes them largest (a short last row is centred); everyone tied for the lead gets a crown, unless everyone is tied. A dial, a quarter circle in the bottom-right corner, limits the display to the first 1, 2, … rounds, with "Total" (every round, the default) last. The selected option sits at the dial's bottom end, highlighted, with earlier rounds fanning up the curve and fading with distance; swipe around the curve to turn it (it clicks into each option) or tap an option. The dial follows the finger from the first touch: the display claims swipes at the bottom and right screen edges ahead of iOS, so a system edge swipe there needs a second swipe. Totals, latest rounds, order, and crowns all follow it. Tiles are laid out to keep clear of the dial. Turning back upright and sideways again keeps the dial where it was, until an entered score changes (adding, editing, or clearing one; moving columns or adding empty rounds or players doesn't count), which resets it to Total. Leaving the match also resets it. It is hidden while there is only one round. No round scores or input. The navigation bar and status bar are hidden and the screen stays awake. Turning back upright returns to the grid. It needs rotation lock off.
6. **Players** (tab): every player, with how many matches they have played. Search by any part of a name (deleted players too). "+" adds a player before they've played, with the next least used color; a name that's already used opens the [name conflict](#name-conflicts) sheet. Tap a name to rename the player everywhere, including past matches. Tap the color swatch to open the system color picker. Swipe to delete: a deleted player keeps their past matches but is no longer offered when picking players, and moves to a collapsed "Deleted Players" group at the bottom with a Restore button. A deleted player can also be restored from the name conflict sheet by typing their name.

On iOS, name dialogs mark Add or Save as the default action and leave Cancel secondary. Both match setup and mid-match player entry use the same prominent Add button and Done key. The score grid hides its scroll indicators without changing scrolling.

In Games, Matches, and Players, swipe left to reveal Delete, or use Edit to show the system's row deletion controls. Each asks for confirmation. For players with a custom color, swipe right or use Edit to reveal Default Color. Deleting a player remains reversible. Deleting a game permanently removes all its matches, while deleting a match removes only that match and its scores. Both keep every player profile.

## Players during a match

- **Rearrange**: touch and hold a player's name, then drag sideways. The whole column, including scores and total, moves with it. Starting a drag ends score entry. Holding the column near the left or right edge of the grid scrolls the grid that way, faster nearer the edge, so a column can be carried to a spot off screen.
- **Add**: "Add Player" in the toolbar picks a previous player or a new name. As in New Match, typing part of a name suggests up to five eligible players, and a separate search field filters the full list of previous players. Neither shows deleted players or anyone already in the match. Selecting a result or submitting a new name adds one player as the last column, with no score in earlier rounds. Submitting a used name opens the [name conflict](#name-conflicts) sheet.
- **Remove**: while a column is being dragged, a red trash column appears past the last one. Dragging at least halfway into it and letting go asks for confirmation, then removes the player and all of their scores from this match permanently. Their profile and other matches stay, and they can be added back as a new blank column. Dropping on the last column only moves the player there, and cancelling leaves them in the last column. A match's only player can't be removed, so the trash column doesn't appear. VoiceOver offers "Remove from Match" as an action on each name.

## Name conflicts

Player names stay unique, so typing a new player whose name is already used (ignoring case, deleted players included) never silently picks or duplicates that player. Instead a "Name Already Used" sheet shows the existing player, with their color, matches played, and whether they're deleted. Tapping a suggestion is an explicit choice and skips the sheet. The same sheet is used in New Match, mid-match Add Player, and the Players tab "+". It offers:

- **Select existing player** (or **Restore existing player** for a deleted one): tap the existing player's row, which ends in a plus (or restore) icon like other picker rows. In New Match the player is checked, and a deleted one is restored when the match starts; mid-match they're added (and restored) right away. On the Players tab only restoring is offered, since an active player is already listed. When the player is already in the match or checked in setup, there's nothing to add, so the sheet just says so.
- **Add new player as "…"**: add someone new under a different name, edited in the sheet's text field.
- **Rename existing … to "…"**: give the existing player the different name, then add the new player under the typed name. The rename applies right away, everywhere, like a color change, even if New Match is later canceled.

Both name actions appear only once the field holds a name that's non-blank and unused, including names typed during the current setup; until then the footer says what's wrong. The sheet opens at half height and scrolls without expanding. Cancel leaves everything as it was, with the typed name still in the field.

## Score entry

- Scores are whole numbers, optionally negative, up to six digits. A blank cell means the player didn't play that round: it counts as 0 in totals but, unlike an entered 0, not as a round played.
- Each keystroke is saved immediately and totals update live. When a cell loses focus it shows the saved value: input is normalized ("007" becomes "7") and unfinished input (a lone "-") is discarded.
- Cells use the number pad. A bar above it adds "−" (toggles the sign) and "Next", since the number pad has neither a minus nor a Return key, plus "Add Round" and "Done".
- **Next moves focus to the next cell and the keyboard stays up.** No hide-and-reshow, no jumpiness. Order is left to right across a round, then the first player of the next round. Pressing Next in the last cell of the last round adds a new round. This is the most important interaction in the app; `iosApp/iosAppUITests/ScoreEntryUITests.swift` covers it.
- "Add Round" adds an empty round manually; on the keyboard bar, focus stays in the current cell. "Done" dismisses the keyboard.
- **Delete a round**: touch and hold its round number, then choose "Delete Round". Only offered for a round with no entries (an entered 0 counts as an entry), even if it's the only round; other round numbers show no menu. Later rounds move up a number, so a scoreboard limited to an earlier round resets to Total if a later round's scores were renumbered. No confirmation, since nothing is lost.

## Haptics

Haptics follow Apple's [guidance](https://developer.apple.com/design/human-interface-guidelines/playing-haptics): each one marks a deliberate action, uses a system pattern for its documented meaning, and plays only when the iPhone's System Haptics setting is on. Standard controls (menus, swipe actions, the color picker) already play their own, so the app adds none to them.

| Moment | Haptic |
|---|---|
| Picking up a column to drag | Medium impact |
| A dragged column passing another | Selection |
| A dragged column entering or leaving the trash column | Selection |
| A dropped column settling into place | Light impact |
| Score keyboard bar buttons (−, Add Round, Done, Next) | Light impact, like a key tap |
| A new round row appearing (Add Round, or Next in the last cell) | Soft impact |
| Round dial moving to another option | Selection |
| Round dial pushed past its first or last option | Rigid impact |
| A rejected player rename | Error |

Typing scores plays nothing extra; the keyboard's own haptics setting covers it.

## Not yet supported

Renaming games or matches; Android.
