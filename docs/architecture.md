# Architecture

Point Tracker is a native iOS app (and, later, a native Android app) built on a shared Kotlin Multiplatform (KMP) core. There is no shared UI layer: no React Native, Flutter, or Compose Multiplatform.

> Status: `shared` (domain, data, presentation) and `iosApp` exist. `androidApp` arrives with Android support.

## Modules

```mermaid
flowchart TB
  subgraph shared["shared/ (Kotlin Multiplatform)"]
    domain["domain: models and scoring rules"]
    data["data: repository and storage adapter"]
    presentation["presentation: screen state and user actions"]
  end
  shared -->|"Apple framework"| ios["iosApp/ (Swift, SwiftUI)"]
  shared -->|"Kotlin/JVM library"| android["androidApp/ (Kotlin, Jetpack Compose), future"]
```

| Module | Owns | Must not |
|---|---|---|
| `shared` / domain | Games, players, scores, scoring rules | Depend on data adapters, platform APIs, or UI |
| `shared` / data | Persistence and any remote access, behind repository interfaces that expose domain types | Leak storage or provider types past the repository boundary |
| `shared` / presentation | Per-screen state (observable flows) and action handlers | Reference SwiftUI, UIKit, Android, or Compose types |
| `iosApp` | SwiftUI views that render shared state and forward user actions | Contain business rules or talk to storage/network directly |
| `androidApp` (future) | Compose views with the same role as `iosApp` | Same as `iosApp` |

Dependencies point inward: frontends depend on `shared/presentation`, presentation depends on domain and data interfaces, and domain depends on nothing app-specific.

Shared code lives under `shared/src/commonMain/kotlin/com/stevendicarlo/pointtracker/`, one package per layer:

- **domain**: `Game`, `Player`, `Match`, and `TrackerData` (everything the app tracks). All immutable. Edits driven by user input (add a game, start a match) return `null` when rejected rather than throwing, so callers can report failure without exceptions crossing into Swift. `TrackerData` checks its own invariants (unique ids, matches reference known games and players), which also validates data loaded from disk.
- **data**: `TrackerRepository` is the single source of truth. It applies domain edits, publishes the result as a `StateFlow<TrackerData>`, and saves every change through the `TrackerStore` interface. `JsonFileTrackerStore` is the only store: one versioned JSON file, written to a temp file and moved into place. Its private DTOs keep serialization out of the domain. Load and save failures surface as `storageProblem`; after a failed load the repository stops saving so the unreadable file is preserved.
- **presentation**: one view model per screen (`GamesViewModel`, `MatchesViewModel`, `NewMatchViewModel`, `MatchViewModel`). Each exposes `state: Flow<…>` derived from the repository plus `currentState` for an immediate read, and action methods. View models hold no coroutine scope, so there is nothing to cancel; the collecting UI owns the subscription's lifetime. Screen logic that Android will need too (score parsing, which cell comes next) lives here, not in Swift.

On iOS, each SwiftUI view creates its view model, seeds `@State` from `currentState`, and collects `state` in `.task`. After its own actions a view also re-reads `currentState`, so the change shows up in the same SwiftUI update instead of after the flow's asynchronous hop. The score grid needs this so a newly added round exists in the same update that focuses it.

Game deletion removes the game and its matches in one repository update. Match history and grid state become unavailable if their game or match is deleted in another window. The store keeps the next game and match IDs so old navigation links and pending confirmations cannot target newly created records. Older saves initialize those counters from the highest stored IDs.

`ScoreField` (iOS) wraps `UITextField` instead of using a SwiftUI `TextField`. On Return, SwiftUI's `onSubmit` resigns the current field before focusing the next one, which makes the keyboard hide and reappear. `ScoreField` returns `false` from `textFieldShouldReturn` and has the next cell call `becomeFirstResponder()` directly, so UIKit transfers focus with the keyboard still up. See [features.md](features.md#score-entry) for the required behavior.

`PlayerNameEntry` similarly intercepts the native Done key in both match setup and mid-match entry. The sheets also share the SwiftUI picker rows and Kotlin substring search and suggestion rules, while each supplies its own eligible players. Setup keeps the field focused for repeated entry; mid-match entry dismisses its sheet after adding one player. A typed name that's already used goes through `NameConflictResolver`, a Kotlin interface implemented by the New Match, Match, and Players view models. It decides which options apply and performs them, so each platform needs only one conflict sheet (`NameConflictSheet` on iOS).

`EnclosingScrollViewFinder` (iOS) finds the `UIScrollView` behind a SwiftUI `List`. The new-match sheet uses it to keep the "All Players" list still when a selection adds a row above it: SwiftUI's `scrollPosition` has no effect on `List`, so the sheet adjusts the UIKit content offset by however much the content grew. Before content overflows, the sheet instead pads the list's section header so the list is pinned to the bottom; it measures with SwiftUI's `ScrollGeometry` because the UIKit scroll view isn't found until after the first layout. The score grid uses it too, to auto-scroll while a column is dragged near an edge: a short main-actor loop moves the content offset each frame and adds the distance scrolled to the drag's travel, so the column stays under the finger.

In the score grid, header, cell, and total views are keyed by player id rather than column index, so a dragged column's views move with it and animate. Score focus is still tracked by position, which is why dragging a column ends score entry first. The trash column exists only during a drag and adds one column step of scrollable width, so the existing edge auto-scroll carries a column into it. A drop counts as removal only when the drag's travel rounds to that extra slot, one past the last column; the live reorder itself never moves a player beyond the last column.

The grid scrolls on both axes in one `ScrollView`, with totals following the last score row. Only the header sits outside it and follows the scroll view's horizontal offset. Its frame needs `minWidth: 0`: without it a header as wide as all columns widens the screen's layout. The Games navigation path controls tab-bar visibility so returning from a match restores it with the navigation transition.

The match screen chooses between grid and scoreboard by measuring the space its root `GeometryReader` is offered, with the safe-area insets added back so the keyboard doesn't make the screen look landscape. Measuring the content itself instead caused a loop: content still laid out for one orientation decided the next. Deleting a player only sets `Player.isDeleted`: matches must reference known players, and keeping the record preserves history. Player colors are palette indices in the domain, plus an optional color the player picked (stored as 0xRRGGBB); `presentation/PlayerColor.kt` resolves them to RGB, so both frontends show the same colors; the standings order and ranks come from `Match.standings`.

## Why this split

- Scoring rules and data handling are written and tested once and stay identical across platforms.
- Each platform keeps a fully native UI and platform conventions.
- Frontends are thin, so adding Android later means writing views, not reimplementing logic.

## Build and integration

- Gradle (Kotlin DSL, version catalog in `gradle/libs.versions.toml`) builds `shared` and, later, `androidApp`.
- `shared` targets `iosArm64`, `iosSimulatorArm64`, and `jvm`. The JVM target exists so `commonTest` runs on the host without an iOS simulator. Intel simulators are not supported, so the Xcode project excludes `x86_64` for simulator builds.
- `iosApp` is an Xcode project that links `shared` as a static `Shared` framework via Gradle's direct integration: the first build phase runs `iosApp/build-shared.sh`, which calls `embedAndSignAppleFrameworkForXcode`. Building iOS therefore requires a JDK.
- Swift interop uses SKIE, which turns `Flow`/`StateFlow` into a Swift `AsyncSequence` and Kotlin enums into Swift enums. Avoid lists of primitives (`List<Int>` becomes `[KotlinInt]`) in state exposed to Swift; wrap them in data classes or pre-format them as strings. Kotlin is pinned to the newest version the latest SKIE release supports; upgrade them together. Kotlin default arguments are not visible from Swift, so pass every argument explicitly.
- Revisit Swift Package Manager / XCFramework distribution only if the iOS app needs to build without Gradle.

See [development.md](development.md) for build, test, and run commands.
