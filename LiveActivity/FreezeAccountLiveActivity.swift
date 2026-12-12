import ActivityKit
import SwiftUI
import WidgetKit

struct FreezeAccountLiveActivity: Widget {
    private let openURL = URL(string: "timepay://freeze")!

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FreezeAccountAttributes.self) { context in
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Color.cyan.opacity(0.22))
                        .frame(width: 40, height: 40)
                    Image(systemName: "snowflake")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.cyan)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("KONTO EINGEFROREN")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.secondary)
                    Text(context.state.reason.isEmpty ? context.state.label : context.state.reason)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                    if context.state.bonusMinutes > 0 {
                        Text("danach +\(context.state.bonusMinutes) Min")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                Text(timerInterval: Date()...context.state.endDate, countsDown: true)
                    .font(.system(size: 20, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.trailing)
                    .frame(minWidth: 64)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .activityBackgroundTint(Color.black.opacity(0.88))
            .activitySystemActionForegroundColor(.white)
            .widgetURL(openURL)

        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Freeze", systemImage: "snowflake")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(.cyan)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerInterval: Date()...context.state.endDate, countsDown: true)
                        .font(.system(size: 18, weight: .bold, design: .rounded).monospacedDigit())
                        .frame(width: 70)
                        .multilineTextAlignment(.trailing)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.reason.isEmpty ? "Konto eingefroren" : context.state.reason)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        if context.state.bonusMinutes > 0 {
                            Text("danach +\(context.state.bonusMinutes) Min Bonus")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(.secondary)
                        }
                        Link(destination: openURL) {
                            Text("In TIMEPAY öffnen")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.white.opacity(0.12), in: Capsule())
                        }
                    }
                }
            } compactLeading: {
                Image(systemName: "snowflake")
                    .foregroundStyle(.cyan)
            } compactTrailing: {
                Text(timerInterval: Date()...context.state.endDate, countsDown: true)
                    .monospacedDigit()
                    .frame(width: 48)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
            } minimal: {
                Image(systemName: "snowflake")
                    .foregroundStyle(.cyan)
            }
        }
    }
}
