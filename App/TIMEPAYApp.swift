import SwiftUI
import SwiftData
import UserNotifications

@main
struct TIMEPAYApp: App {
    @Environment(\.scenePhase) private var scenePhase

    init() {
        UnlockLiveActivityController.registerBackgroundTask()
        UNUserNotificationCenter.current().delegate = TimepayNotificationDelegate.shared
        UnlockSessionNotifier.requestPermissionIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .onChange(of: scenePhase) { _, phase in
                    switch phase {
                    case .active:
                        WinterSnowController.shared.paused = false
                        ActiveSessionStore.shared.cleanupExpiredSessions()
                        Task { await FreezeLiveActivityController.shared.endIfExpired() }
                        PayVolumeCoordinator.restoreIfNeeded()
                        IPAExpiryService.rescheduleReminders()
                    case .inactive, .background:
                        WinterSnowController.shared.paused = true
                    @unknown default:
                        break
                    }
                }
                // PreBooking status refresh happens in RootView.onAppear / Konto hub.
        }
        .modelContainer(SharedModelContainer.shared)
    }
}
