import Foundation

// MARK: - Types

enum BrowserUtilityTimePeriod: Hashable, Sendable {
    case today
    case daysAgo(Int)
    case weeksAgo(Int)
    case month(Date)
}

struct BrowserUtilityTimeSection: Hashable, Identifiable, Sendable {
    let id: String
    let sortDate: Date

    private let period: BrowserUtilityTimePeriod

    /// The section's running head: the day's name for the past week, then
    /// the week, then the month.
    var title: LocalizedStringResource {
        switch period {
        case .today:
            "Today"
        case .daysAgo(1):
            "Yesterday"
        case .daysAgo:
            "\(sortDate, format: .dateTime.weekday(.wide))"
        case .weeksAgo(1):
            "Last Week"
        case .weeksAgo(let count):
            "\(count) weeks ago"
        case .month(let date):
            "\(date, format: .dateTime.month(.wide))"
        }
    }

    /// The date beside the running head, set in caps: the day, the day the
    /// week began, or the month's year.
    var caption: LocalizedStringResource {
        switch period {
        case .today, .daysAgo, .weeksAgo:
            "\(sortDate, format: .dateTime.month(.abbreviated).day())"
        case .month(let date):
            "\(date, format: .dateTime.year())"
        }
    }

    init(
        date: Date,
        now: Date = Date(),
        calendar: Calendar = .autoupdatingCurrent
    ) {
        let today = calendar.startOfDay(for: now)
        let itemDay = calendar.startOfDay(for: min(date, now))
        let daysAgo = max(
            calendar.dateComponents([.day], from: itemDay, to: today).day ?? 0,
            0
        )

        if daysAgo < 7 {
            sortDate = itemDay
            id = "day-\(itemDay.timeIntervalSinceReferenceDate)"
            period = daysAgo == 0 ? .today : .daysAgo(daysAgo)
            return
        }

        if daysAgo < 42 {
            let weeksAgo = max(daysAgo / 7, 1)
            sortDate =
                calendar.date(
                    byAdding: .day,
                    value: -(weeksAgo * 7),
                    to: today
                ) ?? itemDay
            id = "week-\(weeksAgo)"
            period = .weeksAgo(weeksAgo)
            return
        }

        let monthStart =
            calendar.dateInterval(
                of: .month,
                for: itemDay
            )?.start ?? itemDay
        sortDate = monthStart
        id = "month-\(monthStart.timeIntervalSinceReferenceDate)"
        // Every day of a month is one section: the period names the month,
        // not the item's day, or each day would be a section of its own
        // under the month's identity.
        period = .month(monthStart)
    }
}
