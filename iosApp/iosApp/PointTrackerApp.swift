import Shared
import SwiftUI

@main
struct PointTrackerApp: App {
    /// Launch argument that makes the app start empty and keep data in memory only. Set by UI tests.
    static let uiTestingArgument = "-ui-testing"

    private let repository: TrackerRepository = ProcessInfo.processInfo.arguments.contains(uiTestingArgument)
        ? TrackerRepository.companion.inMemory()
        : TrackerRepository.companion.open(
            storageDirectory: URL.applicationSupportDirectory.path(percentEncoded: false)
        )

    var body: some Scene {
        WindowGroup {
            RootView(repository: repository)
        }
    }
}
