import Foundation

/// Opening hours, tickets and free days for the ticketed sites (visiting.json), taken from the
/// official Hellenic Heritage pages of the Greek Ministry of Culture.
struct VisitGuide: Codable {
    struct Rules: Codable {
        /// When the data was last checked against the official pages, as yyyy-MM-dd.
        let checked: String
        let closedOn: LocalizedText
        let freeDays: LocalizedText
        /// Minutes before closing when the last visitors are let in.
        let lastAdmission: Int
    }

    let rules: Rules
    let sites: [String: VisitInfo]
}

struct VisitInfo: Codable {
    /// A stretch of the year with the same hours, such as April 1 – 30.
    struct Opening: Codable {
        /// MM-dd, inclusive; `from` after `to` means the stretch runs over New Year.
        let from: String
        let to: String
        let open: String?
        let close: String?
        /// ISO weekdays the site is closed: 1 Monday … 7 Sunday.
        let closed: [Int]
        /// Weekdays with hours of their own, such as a museum that opens late on Tuesday.
        let days: [Exception]?
        /// Without hours, the site is shut for the season unless a visit can be arranged by phone.
        let byAppointment: Bool?

        struct Exception: Codable, Hashable {
            let on: [Int]
            let open: String
            let close: String
        }

        func contains(month: Int, day: Int) -> Bool {
            let key = month * 100 + day
            let start = Self.key(from), end = Self.key(to)
            return start <= end ? (start...end).contains(key) : key >= start || key <= end
        }

        static func key(_ monthDay: String) -> Int {
            let parts = monthDay.split(separator: "-").compactMap { Int($0) }
            return parts.count == 2 ? parts[0] * 100 + parts[1] : 0
        }
    }

    struct Ticket: Codable {
        let label: LocalizedText?
        /// Nil for free admission.
        let full: Double?
        let reduced: Double?
    }

    let source: URL
    let periods: [Opening]
    let tickets: [Ticket]
    let includes: LocalizedText?
    let duration: LocalizedText
    /// Minutes before closing for the last visitors, where it differs from the general rule.
    let lastAdmission: Int?

    var isFree: Bool { tickets.allSatisfy { $0.full == nil } }
    var lowestPrice: Double? { tickets.compactMap(\.full).min() }

    /// What a visitor finds on a given day, in Greek time.
    enum Day: Equatable {
        case open(String, String, free: Bool)
        case closed
    }

    func day(_ date: Date) -> Day {
        let parts = Self.athens.dateComponents([.year, .month, .day, .weekday], from: date)
        guard let year = parts.year, let month = parts.month, let day = parts.day, let weekday = parts.weekday else { return .closed }
        let iso = weekday == 1 ? 7 : weekday - 1
        if Self.holidayClosure(year: year, month: month, day: day) { return .closed }
        guard let period = periods.first(where: { $0.contains(month: month, day: day) }),
              var open = period.open, var close = period.close, !period.closed.contains(iso) else { return .closed }
        if let own = period.days?.first(where: { $0.on.contains(iso) }) { (open, close) = (own.open, own.close) }
        return .open(open, close, free: !isFree && Self.freeDay(year: year, month: month, day: day, isoWeekday: iso))
    }

    static let athens: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Athens") ?? .current
        return calendar
    }()

    /// January 1, March 25, May 1, Orthodox Easter Sunday, December 25 and 26.
    static func holidayClosure(year: Int, month: Int, day: Int) -> Bool {
        if [(1, 1), (3, 25), (5, 1), (12, 25), (12, 26)].contains(where: { $0 == (month, day) }) { return true }
        let easter = orthodoxEaster(year)
        return easter.month == month && easter.day == day
    }

    /// March 6, April 18, May 18, the last weekend of September, October 28, and the first and
    /// third Sunday of each month from November to March.
    static func freeDay(year: Int, month: Int, day: Int, isoWeekday: Int) -> Bool {
        if [(3, 6), (4, 18), (5, 18), (10, 28)].contains(where: { $0 == (month, day) }) { return true }
        if month == 9, isoWeekday >= 6 {
            // The last Saturday of September and the Sunday after it, even when that Sunday is October 1.
            return day + (isoWeekday == 6 ? 7 : 6) > 30
        }
        if month == 10, day == 1, isoWeekday == 7 { return true }
        if [11, 12, 1, 2, 3].contains(month), isoWeekday == 7 {
            return (1...7).contains(day) || (15...21).contains(day)
        }
        return false
    }

    /// Orthodox Easter Sunday (Julian computus moved to the Gregorian calendar), valid 1900–2099.
    static func orthodoxEaster(_ year: Int) -> (month: Int, day: Int) {
        let a = year % 4, b = year % 7, c = year % 19
        let d = (19 * c + 15) % 30
        let e = (2 * a + 4 * b - d + 34) % 7
        let julianMonth = (d + e + 114) / 31, julianDay = (d + e + 114) % 31 + 1
        var parts = DateComponents(year: year, month: julianMonth, day: julianDay)
        parts.calendar = athens
        guard let julian = athens.date(from: parts), let gregorian = athens.date(byAdding: .day, value: 13, to: julian) else { return (0, 0) }
        let result = athens.dateComponents([.month, .day], from: gregorian)
        return (result.month ?? 0, result.day ?? 0)
    }
}
