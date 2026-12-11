import SwiftUI
import SwiftData

@main
struct TIMEPAYApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(SharedModelContainer.shared)
    }
}
