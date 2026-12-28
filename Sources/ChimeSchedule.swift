import Foundation

public enum ChimeSchedule {
    public static func shouldChime(now: Date, settings: ChimeSettings, calendar: Calendar = .current) -> Bool {
        let components = calendar.dateComponents([.hour, .minute], from: now)
        guard let hour = components.hour, let minute = components.minute else {
            return false
        }

        let overnight = settings.startHour > settings.endHour
        let inWindow = overnight
            ? hour >= settings.startHour || hour < settings.endHour
            : hour >= settings.startHour && hour < settings.endHour
        guard inWindow else {
            return false
        }

        guard isWorkday(shiftDay(for: now, settings: settings, calendar: calendar), settings: settings, calendar: calendar) else {
            return false
        }

        guard settings.frequencyMinutes > 0 else {
            return false
        }

        let minutesSinceMidnight = hour * 60 + minute
        return minutesSinceMidnight % settings.frequencyMinutes == 0
    }

    public static func nextChimeText(now: Date, settings: ChimeSettings, calendar: Calendar = .current) -> String {
        guard settings.enabled else { return "Next: Disabled" }

        if let next = nextMatchingDate(after: now, settings: settings, calendar: calendar) {
            let label = TimeFormatter.timeOfDayFormatter.string(from: next)
            if calendar.isDate(next, inSameDayAs: now) {
                return "Next: \(label)"
            }

            if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
               calendar.isDate(next, inSameDayAs: tomorrow) {
                return "Next: Tomorrow \(label)"
            }

            let weekday = calendar.component(.weekday, from: next)
            return "Next: \(calendar.shortWeekdaySymbols[weekday - 1]) \(label)"
        }

        return "Next: None"
    }

    public static func workdayRemainingText(now: Date, settings: ChimeSettings, calendar: Calendar = .current) -> String {
        let hour = calendar.component(.hour, from: now)
        let minute = calendar.component(.minute, from: now)

        let day = shiftDay(for: now, settings: settings, calendar: calendar)
        guard isWorkday(day, settings: settings, calendar: calendar) else {
            return "No work day today"
        }

        let overnight = settings.startHour > settings.endHour
        if hour >= settings.endHour && (!overnight || hour < settings.startHour) {
            return "Work day ended"
        }

        let remainingMinutes = (settings.endHour * 60 - (hour * 60 + minute) + 24 * 60) % (24 * 60)
        let hoursLeft = remainingMinutes / 60
        let minsLeft = remainingMinutes % 60
        let endLabel = TimeFormatter.workdayEndFormatter.string(from: endDate(for: now, endHour: settings.endHour, calendar: calendar))

        if hoursLeft == 0 {
            return "\(minsLeft) min until \(endLabel)"
        }

        if minsLeft == 0 {
            return "\(hoursLeft) hr\(hoursLeft == 1 ? "" : "s") until \(endLabel)"
        }

        return "\(hoursLeft)h \(minsLeft)m until \(endLabel)"
    }

    /// The day a moment counts toward. A window like 10 PM to 6 AM belongs to the day it starts on.
    public static func shiftDay(for date: Date, settings: ChimeSettings, calendar: Calendar = .current) -> Date {
        let overnight = settings.startHour > settings.endHour
        let hour = calendar.component(.hour, from: date)
        return overnight && hour <= settings.endHour ? dayBefore(date, calendar) : date
    }

    /// When the work window that started on `day` is over.
    public static func shiftEnd(forShiftDay day: Date, settings: ChimeSettings, calendar: Calendar = .current) -> Date {
        let overnight = settings.startHour > settings.endHour
        let endDay = overnight ? calendar.date(byAdding: .day, value: 1, to: day) ?? day : day
        return endDate(for: endDay, endHour: settings.endHour, calendar: calendar)
    }

    /// The start of the next clock minute.
    public static func nextMinute(after date: Date, calendar: Calendar = .current) -> Date {
        calendar.nextDate(after: date, matching: DateComponents(second: 0), matchingPolicy: .nextTime)
            ?? date.addingTimeInterval(60)
    }

    /// "9 AM" on the hour, "9:30 AM" otherwise.
    public static func spokenTime(hour: Int, minute: Int) -> String {
        let clockHour = hour % 12 == 0 ? 12 : hour % 12
        let minutes = minute == 0 ? "" : String(format: ":%02d", minute)
        return "\(clockHour)\(minutes) \(hour < 12 ? "AM" : "PM")"
    }

    static func isWorkday(_ date: Date, settings: ChimeSettings, calendar: Calendar) -> Bool {
        // Monday is index 0 in enabledDays
        let index = (calendar.component(.weekday, from: date) + 5) % 7
        return index < settings.enabledDays.count && settings.enabledDays[index]
    }

    static func dayBefore(_ date: Date, _ calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: -1, to: date) ?? date
    }

    public static func chimeKey(for date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let year = components.year ?? 0
        let month = components.month ?? 0
        let day = components.day ?? 0
        let hour = components.hour ?? 0
        let minute = components.minute ?? 0
        return String(format: "%04d-%02d-%02d-%02d-%02d", year, month, day, hour, minute)
    }

    private static func nextMatchingDate(after now: Date, settings: ChimeSettings, calendar: Calendar) -> Date? {
        guard settings.frequencyMinutes > 0 else { return nil }

        let start = calendar.date(byAdding: .minute, value: 0, to: now) ?? now
        let searchStart = calendar.date(bySetting: .second, value: 0, of: start) ?? start

        for offset in 0..<(7 * 24 * 60) {
            guard let candidate = calendar.date(byAdding: .minute, value: offset, to: searchStart) else {
                continue
            }

            guard shouldChime(now: candidate, settings: settings, calendar: calendar) else {
                continue
            }

            return candidate
        }

        return nil
    }

    private static func endDate(for date: Date, endHour: Int, calendar: Calendar) -> Date {
        let startOfDay = calendar.startOfDay(for: date)
        return calendar.date(bySettingHour: endHour, minute: 0, second: 0, of: startOfDay) ?? date
    }
}
