import Foundation

/// Logical “app day” that can roll at a chosen hour (not only midnight).
enum AppDayClock {
    /// Calendar day that is active at `date` when the day rolls at `resetHour`:00 local time.
    static func logicalDayStart(for date: Date, resetHour: Int, calendar: Calendar = .current) -> Date {
        let hour = min(23, max(0, resetHour))
        let start = calendar.startOfDay(for: date)
        let currentHour = calendar.component(.hour, from: date)
        if currentHour < hour {
            return calendar.date(byAdding: .day, value: -1, to: start) ?? start
        }
        return start
    }

    static func dayKey(for date: Date = .now, resetHour: Int = 0, calendar: Calendar = .current) -> String {
        let day = logicalDayStart(for: date, resetHour: resetHour, calendar: calendar)
        let c = calendar.dateComponents([.year, .month, .day], from: day)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func hourLabel(_ hour: Int) -> String {
        String(format: "%02d:00", min(23, max(0, hour)))
    }

    /// German weekday labels; `weekday` uses Calendar values (1 = Sonntag … 7 = Samstag).
    static func weekdayTitle(_ weekday: Int) -> String {
        switch weekday {
        case 1: return "Sonntag"
        case 2: return "Montag"
        case 3: return "Dienstag"
        case 4: return "Mittwoch"
        case 5: return "Donnerstag"
        case 6: return "Freitag"
        case 7: return "Samstag"
        default: return "Freitag"
        }
    }
}
