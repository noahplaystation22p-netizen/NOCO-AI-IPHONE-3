import ActivityKit
import SwiftUI
import WidgetKit

struct UnlockSessionLiveActivity: Widget {
    private let openURL = URL(string: "timepay://session")!

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: UnlockSessionAttributes.self) { context in
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill((isFinished(context) ? Color.orange : Color.green).opacity(0.2))
                        .frame(width: 40, height: 40)
                    Image(systemName: isFinished(context) ? "checkmark.circle.fill" : "checkmark")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(isFinished(context) ? Color.orange : Color.green)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("TIMEPAY")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.secondary)
                    Text(isFinished(context) ? "Zeit beendet" : context.state.label)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                }

                Spacer()

                if isFinished(context) {
                    Text("0:00")
                        .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.55))
                        .frame(minWidth: 64, alignment: .trailing)
                } else {
                    Text(timerInterval: Date()...context.state.endDate, countsDown: true)
                        .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.trailing)
                        .frame(minWidth: 64)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .activityBackgroundTint(Color.black.opacity(0.85))
            .activitySystemActionForegroundColor(.white)
            .widgetURL(openURL)

        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("TIMEPAY", systemImage: "wave.3.right")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(.cyan)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if isFinished(context) {
                        Text("Ende")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                    } else {
                        Text(timerInterval: Date()...context.state.endDate, countsDown: true)
                            .font(.system(size: 18, weight: .bold, design: .rounded).monospacedDigit())
                            .frame(width: 70)
                            .multilineTextAlignment(.trailing)
                    }
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(isFinished(context) ? "Zeit beendet" : context.state.label)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Link(destination: openURL) {
                        HStack {
                            Image(systemName: "arrow.uturn.backward.circle.fill")
                            Text(isFinished(context) ? "In TIMEPAY öffnen" : "In TIMEPAY öffnen · Stornieren")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.12), in: Capsule())
                    }
                }
            } compactLeading: {
                Image(systemName: isFinished(context) ? "checkmark.circle.fill" : "checkmark.circle.fill")
                    .foregroundStyle(isFinished(context) ? .orange : .green)
            } compactTrailing: {
                if isFinished(context) {
                    Text("Ende")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.orange)
                } else {
                    Text(timerInterval: Date()...context.state.endDate, countsDown: true)
                        .monospacedDigit()
                        .frame(width: 48)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                }
            } minimal: {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(isFinished(context) ? .orange : .green)
            }
        }
    }

    private func isFinished(_ context: ActivityViewContext<UnlockSessionAttributes>) -> Bool {
        context.isStale || context.state.endDate <= Date() || context.state.label == "Zeit beendet"
    }
}
