# Development

## Prerequisites

- macOS on Apple silicon with Xcode (iOS SDK) installed. If `xcode-select -p` points at Command Line Tools, either run `sudo xcode-select -s /Applications/Xcode.app` or prefix commands with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.
- JDK 17 or newer, e.g. `brew install openjdk@21`. Gradle itself comes from the wrapper (`./gradlew`).
- To run the app in a simulator, an iOS simulator runtime (Xcode > Settings > Components).

`iosApp/build-shared.sh` finds a JDK via `JAVA_HOME`, then `/usr/libexec/java_home`, then Homebrew's `openjdk@21`, because Xcode build phases don't inherit your shell environment.

## Common tasks

| Task | Command |
|---|---|
| Run shared tests | `./gradlew :shared:jvmTest` |
| Build iOS app (simulator) | `xcodebuild -project iosApp/iosApp.xcodeproj -scheme iosApp -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build` |
| Run iOS app | Open `iosApp/iosApp.xcodeproj` in Xcode, pick a simulator or device, and Run. Set a development team under Signing & Capabilities for devices. |

Xcode builds the Kotlin framework automatically on every app build. Kotlin changes are picked up on the next Xcode build; no separate step is needed.

## Adding code

- Shared logic: add to the appropriate layer package in `shared/src/commonMain`, with tests in `shared/src/commonTest`. See [architecture.md](architecture.md) for layer rules.
- iOS UI: add Swift files under `iosApp/iosApp/`. The project uses a folder-synchronized group, so new files are picked up without editing the project.
