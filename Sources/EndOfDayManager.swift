import Foundation

/// Tracks whether the end-of-day signal has already fired today
/// and provides the logic to determine when it should fire.
public final class EndOfDayManager {
    private let defaults: UserDefaults

    private enum Keys {
        static let lastEndOfDayDate = "lastEndOfDayDate"
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// True during the first hour after the work window ends, on a workday, once a day.
    /// Opening the app or waking the Mac later than that stays quiet.
    public func shouldFireEndOfDay(now: Date, settings: ChimeSettings, calendar: Calendar = .current) -> Bool {
        guard calendar.component(.hour, from: now) == settings.endHour else { return false }

        let day = ChimeSchedule.shiftDay(for: now, settings: settings, calendar: calendar)
        guard ChimeSchedule.isWorkday(day, settings: settings, calendar: calendar) else { return false }

        return !hasFired(on: now, calendar: calendar)
    }

    public func hasFired(on date: Date, calendar: Calendar = .current) -> Bool {
        defaults.string(forKey: Keys.lastEndOfDayDate) == dateKey(for: date, calendar: calendar)
    }

    /// Mark end-of-day as fired for today so it won't repeat.
    public func markFired(now: Date, calendar: Calendar = .current) {
        defaults.set(dateKey(for: now, calendar: calendar), forKey: Keys.lastEndOfDayDate)
    }

    private func dateKey(for date: Date, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        let year = components.year ?? 0
        let month = components.month ?? 0
        let day = components.day ?? 0
        return String(format: "%04d-%02d-%02d", year, month, day)
    }
}
