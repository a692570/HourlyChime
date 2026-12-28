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
        try testFirstTimerCheckIsTheNextMinute()
        try testEndOfDayOnlyRightAfterWork()
        try testOvernightStatsStayOnOneDay()
        try testWorkedHoursStopAtTheEndOfWork()
        try testRestDaySaysSo()
        try testMatchingHoursAreNotSaved()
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

    private static func testFirstTimerCheckIsTheNextMinute() throws {
        let calendar = utcCalendar()
        let launch = makeDate(calendar: calendar, year: 2026, month: 3, day: 16, hour: 8, minute: 59).addingTimeInterval(30)
        let next = ChimeSchedule.nextMinute(after: launch, calendar: calendar)
        try expect(next == makeDate(calendar: calendar, year: 2026, month: 3, day: 16, hour: 9, minute: 0), "expected 9:00, got \(next)")
    }

    private static func testEndOfDayOnlyRightAfterWork() throws {
        let calendar = utcCalendar()
        try withScratchDefaults { defaults in
            let manager = EndOfDayManager(defaults: defaults)
            func fires(_ hour: Int) -> Bool {
                let date = makeDate(calendar: calendar, year: 2026, month: 3, day: 16, hour: hour, minute: 5)
                return manager.shouldFireEndOfDay(now: date, settings: makeSettings(), calendar: calendar)
            }
            try expect(fires(18), "expected the alert at 6:05 PM")
            try expect(!fires(23), "expected no alert when opened at 11 PM")
            manager.markFired(now: makeDate(calendar: calendar, year: 2026, month: 3, day: 16, hour: 18, minute: 0), calendar: calendar)
            try expect(!fires(18), "expected the alert only once a day")
        }
    }

    private static func testOvernightStatsStayOnOneDay() throws {
        let calendar = utcCalendar()
        let settings = makeSettings()
        settings.startHour = 22
        settings.endHour = 6
        try withScratchDefaults { defaults in
            let stats = DailyStatsTracker(defaults: defaults)
            let evening = makeDate(calendar: calendar, year: 2026, month: 3, day: 16, hour: 22, minute: 0)
            let morning = makeDate(calendar: calendar, year: 2026, month: 3, day: 17, hour: 6, minute: 0)
            let eveningDay = ChimeSchedule.shiftDay(for: evening, settings: settings, calendar: calendar)
            let morningDay = ChimeSchedule.shiftDay(for: morning, settings: settings, calendar: calendar)
            stats.recordWorkStartIfNeeded(now: evening, day: eveningDay, calendar: calendar)
            stats.incrementPomodoro(for: eveningDay, calendar: calendar)
            let summary = stats.summaryString(day: morningDay, until: morning, calendar: calendar)
            try expect(summary == "1 pomodoro completed, 8 hrs worked", "got: \(summary)")
        }
    }

    private static func testWorkedHoursStopAtTheEndOfWork() throws {
        let calendar = utcCalendar()
        let start = makeDate(calendar: calendar, year: 2026, month: 3, day: 16, hour: 9, minute: 0)
        let night = makeDate(calendar: calendar, year: 2026, month: 3, day: 16, hour: 23, minute: 0)
        let end = min(night, ChimeSchedule.shiftEnd(forShiftDay: night, settings: makeSettings(), calendar: calendar))
        try withScratchDefaults { defaults in
            let stats = DailyStatsTracker(defaults: defaults)
            stats.recordWorkStartIfNeeded(now: start, day: start, calendar: calendar)
            let hours = stats.workedHours(day: night, until: end, calendar: calendar)
            try expect(hours == 9, "expected 9 hours, got \(hours)")
        }
    }

    private static func testRestDaySaysSo() throws {
        let calendar = utcCalendar()
        let saturday = makeDate(calendar: calendar, year: 2026, month: 3, day: 21, hour: 10, minute: 0)
        let text = ChimeSchedule.workdayRemainingText(now: saturday, settings: makeSettings(), calendar: calendar)
        try expect(text == "No work day today", "got: \(text)")
    }

    private static func testMatchingHoursAreNotSaved() throws {
        let settings = makeSettings()
        let viewModel = SettingsViewModel(settings: settings)
        viewModel.startHour = 18
        viewModel.endHour = 18
        viewModel.save(to: settings)
        try expect(settings.startHour == 9, "matching hours should not be saved")
    }

    private static func withScratchDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let name = "hourlychime.checks"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        defer { defaults.removePersistentDomain(forName: name) }
        try body(defaults)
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
