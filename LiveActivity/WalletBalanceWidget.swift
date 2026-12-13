import WidgetKit
import SwiftUI

struct WalletEntry: TimelineEntry {
    let date: Date
    let balance: Int
    let streak: Int
    let sessionEnd: Date?
}

struct WalletTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> WalletEntry {
        WalletEntry(date: .now, balance: 42, streak: 4, sessionEnd: Date().addingTimeInterval(300))
    }

    func getSnapshot(in context: Context, completion: @escaping (WalletEntry) -> Void) {
        completion(currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WalletEntry>) -> Void) {
        let entry = currentEntry()
        var dates: [Date] = [Date().addingTimeInterval(60)]
        if let end = entry.sessionEnd, end > Date() {
            dates.append(end)
            // Refresh every minute while session runs.
            var t = Date().addingTimeInterval(60)
            while t < end {
                dates.append(t)
                t = t.addingTimeInterval(60)
            }
        }
        let entries = dates.map { d in
            WalletEntry(date: d, balance: entry.balance, streak: entry.streak, sessionEnd: entry.sessionEnd)
        }
        let refresh = entry.sessionEnd.map { min($0, Date().addingTimeInterval(15 * 60)) } ?? Date().addingTimeInterval(15 * 60)
        completion(Timeline(entries: entries.isEmpty ? [entry] : entries, policy: .after(refresh)))
    }

    private func currentEntry() -> WalletEntry {
        let end = TimepaySharedStore.sessionEndDate
        let activeEnd = (end != nil && end! > Date()) ? end : nil
        return WalletEntry(
            date: .now,
            balance: TimepaySharedStore.balanceMinutes,
            streak: TimepaySharedStore.streakCount,
            sessionEnd: activeEnd
        )
    }
}

struct WalletBalanceWidget: Widget {
    let kind = "TIMEPAYWallet"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: WalletTimelineProvider()) { entry in
            WalletWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    WalletWidgetBackground()
                }
        }
        .configurationDisplayName("TIMEPAY Wallet")
        .description("Guthaben, Streak und laufende Freischaltung.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline
        ])
    }
}

private struct WalletWidgetBackground: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryCircular, .accessoryRectangular, .accessoryInline:
            AccessoryWidgetBackground()
        default:
            ZStack {
                Color.black.opacity(0.55)
                LinearGradient(
                    colors: [
                        Color(red: 0.12, green: 0.35, blue: 0.95).opacity(0.55),
                        Color(red: 0.2, green: 0.85, blue: 1.0).opacity(0.25),
                        Color.clear
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
    }
}

struct WalletWidgetView: View {
    let entry: WalletEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryInline:
            inlineBody
        case .accessoryCircular:
            circularBody
        case .accessoryRectangular:
            rectangularBody
        default:
            homeBody
        }
    }

    private var homeBody: some View {
        Link(destination: URL(string: "timepay://wallet")!) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("TIMEPAY")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.7))
                    Spacer()
                    HStack(spacing: 3) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.orange)
                        Text("\(entry.streak)")
                            .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.white)
                    }
                    .widgetAccentable()
                    Image(systemName: "wave.3.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.cyan.opacity(0.9))
                }

                Spacer(minLength: 0)

                Text("\(entry.balance)")
                    .font(.system(size: family == .systemMedium ? 44 : 36, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.7)
                    .contentTransition(.numericText())

                Text("Minuten")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.65))

                if let end = entry.sessionEnd, end > Date() {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 6, height: 6)
                        Text(timerInterval: Date()...end, countsDown: true)
                            .font(.system(size: 14, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(Color.green)
                        if family == .systemMedium {
                            Text("läuft")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                    }
                    .padding(.top, 2)
                }
            }
            .padding(16)
        }
    }

    private var circularBody: some View {
        VStack(spacing: 1) {
            Image(systemName: "flame.fill")
                .font(.system(size: 14, weight: .bold))
            Text("\(entry.streak)")
                .font(.system(size: 18, weight: .bold, design: .rounded).monospacedDigit())
                .minimumScaleFactor(0.6)
        }
        .widgetAccentable()
        .widgetURL(URL(string: "timepay://wallet"))
    }

    private var rectangularBody: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("TIMEPAY")
                .font(.system(size: 12, weight: .bold, design: .rounded))
            Text("\(entry.balance) Min")
                .font(.system(size: 20, weight: .bold, design: .rounded).monospacedDigit())
                .minimumScaleFactor(0.7)
            Label("\(entry.streak)", systemImage: "flame.fill")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .widgetAccentable()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(URL(string: "timepay://wallet"))
    }

    private var inlineBody: some View {
        Label("\(entry.balance) Min · \(entry.streak)", systemImage: "flame.fill")
            .widgetAccentable()
            .widgetURL(URL(string: "timepay://wallet"))
    }
}
