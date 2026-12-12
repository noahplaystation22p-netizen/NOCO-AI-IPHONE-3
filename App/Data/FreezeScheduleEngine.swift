import Foundation
import SwiftData

enum FreezeScheduleEngine {
    /// Whether any enabled schedule covers `date` in the current calendar/timezone.
    static func isScheduleFrozen(at date: Date = Date(), in context: ModelContext) -> Bool {
        activeSchedule(at: date, in: context) != nil
    }

    static func activeSchedule(at date: Date = Date(), in context: ModelContext) -> FreezeSchedule? {
        let cal = Calendar.current
        let weekdayBit = Self.weekdayBit(for: date, calendar: cal)
        let minutes = Self.minutesFromMidnight(date, calendar: cal)
        let schedules = (try? context.fetch(FetchDescriptor<FreezeSchedule>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
        return schedules.first { schedule in
            guard schedule.isEnabled else { return false }
            guard schedule.weekdayMask & weekdayBit != 0 else { return false }
            return Self.contains(minutes: minutes, start: schedule.startMinutes, end: schedule.endMinutes)
        }
    }

    /// Next start of any enabled schedule after `date` (best-effort, looks ahead 8 days).
    static func nextFreezeStart(after date: Date = Date(), in context: ModelContext) -> (schedule: FreezeSchedule, date: Date)? {
        let schedules = ((try? context.fetch(FetchDescriptor<FreezeSchedule>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? [])
            .filter(\.isEnabled)
        guard !schedules.isEmpty else { return nil }

        let cal = Calendar.current
        var best: (FreezeSchedule, Date)?
        for dayOffset in 0..<8 {
            guard let day = cal.date(byAdding: .day, value: dayOffset, to: date) else { continue }
            let dayStart = cal.startOfDay(for: day)
            let bit = weekdayBit(for: day, calendar: cal)
            for schedule in schedules where schedule.weekdayMask & bit != 0 {
                let start = cal.date(byAdding: .minute, value: schedule.startMinutes, to: dayStart) ?? dayStart
                if start <= date { continue }
                if best == nil || start < best!.1 {
                    best = (schedule, start)
                }
            }
        }
        return best.map { ($0.0, $0.1) }
    }

    /// End of the currently active window (handles midnight wrap).
    static func activeWindowEnd(at date: Date = Date(), in context: ModelContext) -> Date? {
        guard let schedule = activeSchedule(at: date, in: context) else { return nil }
        let cal = Calendar.current
        let dayStart = cal.startOfDay(for: date)
        let minutes = minutesFromMidnight(date, calendar: cal)
        if schedule.endMinutes > schedule.startMinutes {
            return cal.date(byAdding: .minute, value: schedule.endMinutes, to: dayStart)
        }
        // Crosses midnight: if we're after start, end is tomorrow's endMinutes; if before end, end is today.
        if minutes >= schedule.startMinutes {
            let tomorrow = cal.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
            return cal.date(byAdding: .minute, value: schedule.endMinutes, to: tomorrow)
        }
        return cal.date(byAdding: .minute, value: schedule.endMinutes, to: dayStart)
    }

    static func contains(minutes: Int, start: Int, end: Int) -> Bool {
        if start == end { return true } // full day
        if end > start {
            return minutes >= start && minutes < end
        }
        // Crosses midnight: e.g. 22:00–06:00
        return minutes >= start || minutes < end
    }

    static func weekdayBit(for date: Date, calendar: Calendar = .current) -> Int {
        // Calendar: 1=Sun … 7=Sat → bit 1<<0 … 1<<6
        let weekday = calendar.component(.weekday, from: date)
        return 1 << (weekday - 1)
    }

    static func minutesFromMidnight(_ date: Date, calendar: Calendar = .current) -> Int {
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        return (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
    }

    static func formatTime(minutes: Int) -> String {
        String(format: "%02d:%02d", minutes / 60, minutes % 60)
    }
}
