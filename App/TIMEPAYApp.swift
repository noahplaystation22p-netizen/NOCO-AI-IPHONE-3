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
                    if phase == .active {
                        ActiveSessionStore.shared.cleanupExpiredSessions()
                        Task { await FreezeLiveActivityController.shared.endIfExpired() }
                        PayVolumeCoordinator.restoreIfNeeded()
                        TimepayNotifier.clearEphemeralDeliveredNotifications()
                        IPAExpiryService.rescheduleReminders()
                    }
                }
                // PreBooking status refresh happens in RootView.onAppear / Konto hub.
        }
        .modelContainer(SharedModelContainer.shared)
    }
}
