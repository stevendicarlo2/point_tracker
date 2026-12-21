# Architecture

Point Tracker is a native iOS app (and, later, a native Android app) built on a shared Kotlin Multiplatform (KMP) core. There is no shared UI layer: no React Native, Flutter, or Compose Multiplatform.

> Status: planned. No code exists yet; this describes the intended layout and boundaries.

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

## Why this split

- Scoring rules and data handling are written and tested once and stay identical across platforms.
- Each platform keeps a fully native UI and platform conventions.
- Frontends are thin, so adding Android later means writing views, not reimplementing logic.

## Build and integration

- Gradle (Kotlin DSL, version catalog) builds `shared` and `androidApp`.
- `iosApp` is an Xcode project that links `shared` via Gradle's direct integration (`embedAndSignAppleFrameworkForXcode` build phase). Building iOS therefore requires a JDK.
- Swift interop: Kotlin exposes APIs to Swift through Objective-C by default, which makes `Flow`, `suspend` functions, and sealed classes awkward. Plan to use SKIE (or Swift export once mature) to get native-feeling Swift APIs.
- Revisit Swift Package Manager / XCFramework distribution only if the iOS app needs to build without Gradle.
