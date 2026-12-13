import SwiftUI

/// Shared Apple-style wheels for hours / minutes / durations (no +/- steppers).
enum TimeWheels {

    struct HourMinute: View {
        let title: String
        @Binding var totalMinutes: Int
        var showTitleValue: Bool = true

        private var hour: Binding<Int> {
            Binding(
                get: { min(23, max(0, totalMinutes / 60)) },
                set: { h in totalMinutes = min(23, max(0, h)) * 60 + (totalMinutes % 60) }
            )
        }

        private var minute: Binding<Int> {
            Binding(
                get: { min(59, max(0, totalMinutes % 60)) },
                set: { m in totalMinutes = (totalMinutes / 60) * 60 + min(59, max(0, m)) }
            )
        }

        var body: some View {
            VStack(alignment: .leading, spacing: 6) {
                if showTitleValue {
                    HStack {
                        Text(title)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        Spacer()
                        Text(String(format: "%02d:%02d", totalMinutes / 60, totalMinutes % 60))
                            .font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(TimepayTheme.accentCyan)
                    }
                }

                HStack(spacing: 0) {
                    Picker("Stunde", selection: hour) {
                        ForEach(0..<24, id: \.self) { h in
                            Text("\(h) Std").tag(h)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(maxWidth: .infinity)
                    .clipped()

                    Picker("Minute", selection: minute) {
                        ForEach(0..<60, id: \.self) { m in
                            Text(String(format: "%02d Min", m)).tag(m)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(maxWidth: .infinity)
                    .clipped()
                }
                .frame(height: 128)
            }
        }
    }

    struct HourOnly: View {
        let title: String
        @Binding var hour: Int

        var body: some View {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Text(AppDayClock.hourLabel(hour))
                        .font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
                Picker(title, selection: $hour) {
                    ForEach(0..<24, id: \.self) { h in
                        Text(AppDayClock.hourLabel(h)).tag(h)
                    }
                }
                .pickerStyle(.wheel)
                .frame(height: 128)
            }
        }
    }

    /// Minutes + seconds for waits (e.g. Cooling custom / Cooldown custom).
    struct Duration: View {
        let title: String
        @Binding var totalSeconds: Int
        var maxMinutes: Int = 60

        private var minutes: Binding<Int> {
            Binding(
                get: { min(maxMinutes, max(0, totalSeconds / 60)) },
                set: { m in
                    let sec = totalSeconds % 60
                    totalSeconds = min(maxMinutes, max(0, m)) * 60 + sec
                }
            )
        }

        private var seconds: Binding<Int> {
            Binding(
                get: { min(59, max(0, totalSeconds % 60)) },
                set: { s in
                    let minPart = totalSeconds / 60
                    totalSeconds = minPart * 60 + min(59, max(0, s))
                }
            )
        }

        var body: some View {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Text(PaymentService.lockLabel(totalSeconds))
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
                HStack(spacing: 0) {
                    Picker("Minuten", selection: minutes) {
                        ForEach(0...maxMinutes, id: \.self) { m in
                            Text("\(m) Min").tag(m)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(maxWidth: .infinity)
                    .clipped()

                    Picker("Sekunden", selection: seconds) {
                        ForEach(0..<60, id: \.self) { s in
                            Text(String(format: "%02d s", s)).tag(s)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(maxWidth: .infinity)
                    .clipped()
                }
                .frame(height: 128)
            }
        }
    }

    struct IntWheel: View {
        let title: String
        @Binding var value: Int
        let range: ClosedRange<Int>
        var unit: String = ""
        var step: Int = 1
        var zeroLabel: String? = nil

        private var values: [Int] {
            let s = max(1, step)
            let lo = range.lowerBound
            let hi = range.upperBound
            guard hi >= lo else { return [lo] }
            var list = Array(stride(from: lo, through: hi, by: s))
            if list.last != hi { list.append(hi) }
            return list
        }

        private var display: String {
            if value == 0, let zeroLabel { return zeroLabel }
            return unit.isEmpty ? "\(value)" : "\(value) \(unit)"
        }

        var body: some View {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Text(display)
                        .font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(TimepayTheme.accentCyan)
                }
                Picker(title, selection: Binding(
                    get: { value },
                    set: { new in
                        // Snap to nearest allowed value if needed.
                        if values.contains(new) {
                            value = new
                        } else if let nearest = values.min(by: { abs($0 - new) < abs($1 - new) }) {
                            value = nearest
                        }
                    }
                )) {
                    ForEach(values, id: \.self) { v in
                        if v == 0, let zeroLabel {
                            Text(zeroLabel).tag(v)
                        } else {
                            Text(unit.isEmpty ? "\(v)" : "\(v) \(unit)").tag(v)
                        }
                    }
                }
                .pickerStyle(.wheel)
                .frame(height: 120)
                .onAppear {
                    if !values.contains(value), let nearest = values.min(by: { abs($0 - value) < abs($1 - value) }) {
                        value = nearest
                    }
                }
            }
        }
    }
}
