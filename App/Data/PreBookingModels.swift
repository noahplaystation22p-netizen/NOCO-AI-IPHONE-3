import Foundation
import SwiftData

enum PreBookingStatus: String, Codable {
    case planned
    case redeemable
    case redeemed
    case expired
    case failed
}

@Model
final class PreBooking {
    @Attribute(.unique) var id: UUID
    /// Unlock minutes the user will receive on redeem.
    var minutesBooked: Int
    var normalPriceMinutes: Int
    var discountPercent: Int
    var paidPriceMinutes: Int
    /// Planned session start (local).
    var plannedStart: Double
    /// Last moment the booking can be redeemed (end of planned local day).
    var redeemDeadline: Double
    /// `planned` | `redeemable` | `redeemed` | `expired` | `failed`
    var statusRaw: String
    var requestId: String
    var createdAt: Date
    var redeemedAt: Double
    var sessionStart: Double
    var sessionEnd: Double
    var failureNote: String

    init(
        id: UUID = UUID(),
        minutesBooked: Int,
        paidPriceMinutes: Int,
        plannedStart: Date,
        discountPercent: Int = 20,
        requestId: String = UUID().uuidString,
        createdAt: Date = .now
    ) {
        self.id = id
        self.minutesBooked = minutesBooked
        self.normalPriceMinutes = minutesBooked
        self.discountPercent = discountPercent
        self.paidPriceMinutes = paidPriceMinutes
        self.plannedStart = plannedStart.timeIntervalSince1970
        let cal = Calendar.current
        let dayEnd = cal.date(bySettingHour: 23, minute: 59, second: 59, of: plannedStart) ?? plannedStart.addingTimeInterval(86400)
        self.redeemDeadline = dayEnd.timeIntervalSince1970
        self.statusRaw = PreBookingStatus.planned.rawValue
        self.requestId = requestId
        self.createdAt = createdAt
        self.redeemedAt = 0
        self.sessionStart = 0
        self.sessionEnd = 0
        self.failureNote = ""
    }

    var status: PreBookingStatus {
        get { PreBookingStatus(rawValue: statusRaw) ?? .planned }
        set { statusRaw = newValue.rawValue }
    }

    var plannedStartDate: Date { Date(timeIntervalSince1970: plannedStart) }
    var redeemDeadlineDate: Date { Date(timeIntervalSince1970: redeemDeadline) }
    var savingsMinutes: Int { max(0, normalPriceMinutes - paidPriceMinutes) }

    var plannedEndDate: Date {
        plannedStartDate.addingTimeInterval(TimeInterval(minutesBooked * 60))
    }
}

enum PreBookingPricing {
    static let minMinutes = 20
    static let minLeadSeconds: TimeInterval = 60 * 60
    static let discountPercent = 20

    static func paidPrice(for minutes: Int) -> Int {
        let m = max(0, minutes)
        guard m > 0 else { return 0 }
        let raw = Double(m) * (1.0 - Double(discountPercent) / 100.0)
        return max(1, Int(raw.rounded(.down)))
    }

    static func validate(minutes: Int, start: Date, now: Date = Date()) -> String? {
        if minutes < minMinutes { return "Mindestens \(minMinutes) Minuten buchen" }
        if start.timeIntervalSince(now) < minLeadSeconds {
            return "Mindestens 60 Minuten Vorlauf nötig"
        }
        return nil
    }
}
