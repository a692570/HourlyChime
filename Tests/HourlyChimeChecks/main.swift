import Cocoa
import HourlyChimeCore

enum CheckFailure: Error, CustomStringConvertible {
    case failed(String)

    var description: String {
        switch self {
        case .failed(let message):
            return message
        }
    }
}

@main
struct Checks {
    static func main() throws {
        try testShouldChimeDuringActiveWindowOnEnabledDay()
        try testShouldNotChimeBeforeStartHour()
        try testNextChimeTextMentionsTomorrowAfterHours()
        try testNextChimeTextNamesTheDayWhenItIsNotTomorrow()
        try testOvernightWindowBelongsToTheDayItStarts()
        try testSpokenTimeIncludesMinutes()
        try testBedtimeNudgeIsOffByDefault()
        try testQuitMenuItemIsEnabled()
        print("HourlyChime checks passed")
    }

    private static func testShouldChimeDuringActiveWindowOnEnabledDay() throws {
        let calendar = utcCalendar()
        let settings = makeSettings()
        let date = makeDate(calendar: calendar, year: 2026, month: 3, day: 16, hour: 9, minute: 0)

        guard ChimeSchedule.shouldChime(now: date, settings: settings, calendar: calendar) else {
            throw CheckFailure.failed("expected chime at 9:00 on enabled Monday")
        }
    }

    private static func testShouldNotChimeBeforeStartHour() throws {
        let calendar = utcCalendar()
        let settings = makeSettings()
        let date = makeDate(calendar: calendar, year: 2026, month: 3, day: 16, hour: 8, minute: 0)

        guard !ChimeSchedule.shouldChime(now: date, settings: settings, calendar: calendar) else {
            throw CheckFailure.failed("expected no chime before start hour")
        }
    }

    private static func testNextChimeTextMentionsTomorrowAfterHours() throws {
        let calendar = utcCalendar()
        let settings = makeSettings()
        settings.enabledDays[1] = true
        let date = makeDate(calendar: calendar, year: 2026, month: 3, day: 16, hour: 18, minute: 30)

        let text = ChimeSchedule.nextChimeText(now: date, settings: settings, calendar: calendar)
        guard text.contains("Tomorrow") else {
            throw CheckFailure.failed("expected tomorrow label, got: \(text)")
        }
    }

    private static func expect(_ condition: Bool, _ message: String) throws {
        guard condition else { throw CheckFailure.failed(message) }
    }

    private static func testNextChimeTextNamesTheDayWhenItIsNotTomorrow() throws {
        let calendar = utcCalendar()
        let date = makeDate(calendar: calendar, year: 2026, month: 3, day: 16, hour: 18, minute: 30)
        let text = ChimeSchedule.nextChimeText(now: date, settings: makeSettings(), calendar: calendar)
        try expect(!text.contains("Tomorrow") && text.contains("Mon"), "expected the weekday name, got: \(text)")
    }

    private static func testOvernightWindowBelongsToTheDayItStarts() throws {
        let calendar = utcCalendar()
        let settings = makeSettings()
        settings.startHour = 22
        settings.endHour = 6
        func chimes(day: Int, hour: Int) -> Bool {
            let date = makeDate(calendar: calendar, year: 2026, month: 3, day: day, hour: hour, minute: 0)
            return ChimeSchedule.shouldChime(now: date, settings: settings, calendar: calendar)
        }
        try expect(chimes(day: 16, hour: 23), "expected chime Monday 11 PM")
        try expect(chimes(day: 17, hour: 2), "expected chime early Tuesday, part of Monday's window")
        try expect(!chimes(day: 16, hour: 2), "expected no chime early Monday")
        try expect(!chimes(day: 17, hour: 23), "expected no chime Tuesday 11 PM")
    }

    private static func testSpokenTimeIncludesMinutes() throws {
        let cases = [(9, 0, "9 AM"), (9, 30, "9:30 AM"), (0, 15, "12:15 AM"), (12, 0, "12 PM"), (21, 45, "9:45 PM")]
        for (hour, minute, want) in cases {
            let got = ChimeSchedule.spokenTime(hour: hour, minute: minute)
            try expect(got == want, "expected \(want), got \(got)")
        }
    }

    private static func testBedtimeNudgeIsOffByDefault() throws {
        try expect(!ChimeSettings().bedtimeNudge, "bedtime nudge should start off")
    }

    private static func testQuitMenuItemIsEnabled() throws {
        _ = NSApplication.shared
        let target = AppDelegate()
        let menu = AppMenuBuilder.makeMenu(
            target: target, now: Date(), settings: makeSettings(), muteUntil: nil,
            pomodoroSession: PomodoroSessionManager(), launchAtLoginEnabled: false
        )
        menu.update()
        for item in menu.items {
            guard let action = item.action else { continue }
            try expect((item.target as? NSObject)?.responds(to: action) == true, "\(item.title) points at something that cannot do it")
            try expect(item.isEnabled, "\(item.title) is greyed out")
        }
        try expect(menu.items.contains { $0.title == "Quit" }, "Quit is missing")
    }

    private static func makeSettings() -> ChimeSettings {
        let settings = ChimeSettings()
        settings.enabled = true
        settings.enabledDays = [true, false, false, false, false, false, false]
        settings.startHour = 9
        settings.endHour = 18
        settings.frequencyMinutes = 60
        return settings
    }

    private static func utcCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private static func makeDate(calendar: Calendar, year: Int, month: Int, day: Int, hour: Int, minute: Int) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        components.second = 0
        components.timeZone = calendar.timeZone

        return calendar.date(from: components)!
    }
}
