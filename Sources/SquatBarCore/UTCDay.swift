import Foundation

public enum UTCDay {
    public static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }()

    /// Returns `YYYY-MM-DD` in UTC.
    public static func key(for date: Date) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let year = comps.year ?? 1970
        let month = comps.month ?? 1
        let day = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    /// Returns true if `date` falls within `[23:00, 23:01)` UTC.
    public static func isInDailyReminderWindow(_ date: Date) -> Bool {
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        return comps.hour == 23 && comps.minute == 0
    }
}
