import SwiftUI
import SwiftData

@main
struct TIMEPAYApp: App {
    init() {
        UnlockSessionNotifier.requestPermissionIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(SharedModelContainer.shared)
    }
}
