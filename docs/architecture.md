# Architecture

Point Tracker is a native iOS app (and, later, a native Android app) built on a shared Kotlin Multiplatform (KMP) core. There is no shared UI layer: no React Native, Flutter, or Compose Multiplatform.

> Status: `shared` (domain + presentation) and `iosApp` exist. The data layer arrives with persistence; `androidApp` arrives with Android support.

## Modules

```mermaid
flowchart TB
  subgraph shared["shared/ (Kotlin Multiplatform)"]
    domain["domain: models and scoring rules"]
    data["data: repositories and persistence/network adapters"]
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

Shared code lives under `shared/src/commonMain/kotlin/com/stevendicarlo/pointtracker/`, one package per layer (`domain`, `presentation`). Domain types are immutable; each operation returns a new value and rejects invalid input with `IllegalArgumentException`. View models validate input before calling the domain so exceptions never cross into Swift.

On iOS, `ScoreboardModel.swift` is a thin `@Observable` adapter: it mirrors the shared `StateFlow` into SwiftUI and forwards actions. It must not grow game logic.

## Why this split

- Scoring rules and data handling are written and tested once and stay identical across platforms.
- Each platform keeps a fully native UI and platform conventions.
- Frontends are thin, so adding Android later means writing views, not reimplementing logic.

## Build and integration

- Gradle (Kotlin DSL, version catalog in `gradle/libs.versions.toml`) builds `shared` and, later, `androidApp`.
- `shared` targets `iosArm64`, `iosSimulatorArm64`, and `jvm`. The JVM target exists so `commonTest` runs on the host without an iOS simulator. Intel simulators are not supported, so the Xcode project excludes `x86_64` for simulator builds.
- `iosApp` is an Xcode project that links `shared` as a static `Shared` framework via Gradle's direct integration: the first build phase runs `iosApp/build-shared.sh`, which calls `embedAndSignAppleFrameworkForXcode`. Building iOS therefore requires a JDK.
- Swift interop uses SKIE, which turns `StateFlow` into a Swift `AsyncSequence`. Kotlin is pinned to the newest version the latest SKIE release supports; upgrade them together. Kotlin default arguments are not visible from Swift, so pass every argument explicitly.
- Revisit Swift Package Manager / XCFramework distribution only if the iOS app needs to build without Gradle.

See [development.md](development.md) for build, test, and run commands.
