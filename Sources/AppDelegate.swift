import Cocoa
import ServiceManagement

public final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var chimeTimer: DispatchSourceTimer?
    private var menuUpdateTimer: Timer?
    private var muteUntil: Date?
    private var lastPlayedChimeKey: String?
    private let settings: ChimeSettings
    private let notificationManager: NotificationManager
    private let pomodoroSession = PomodoroSessionManager()
    private var pomodoroTimer: Timer?
    private let settingsWindowController: SettingsWindowController

    // Feature: end-of-day signal
    private let endOfDayManager = EndOfDayManager()

    // Feature: bedtime nudge at 12:20 AM
    private let bedtimeNudgeManager = BedtimeNudgeManager()

    // Feature: daily stats tracking
    private let dailyStats = DailyStatsTracker()

    public init(settings: ChimeSettings = ChimeSettings(), notificationManager: NotificationManager = NotificationManager()) {
        self.settings = settings
        self.notificationManager = notificationManager
        self.settingsWindowController = SettingsWindowController(settings: settings)
        super.init()
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        notificationManager.requestAuthorization()
        SoundPlayer.prepare()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "🔔"
        statusItem.button?.toolTip = "Hourly Chime"

        settings.load()

        rebuildMenu()
        startChimeTimer()
        startMenuUpdateTimer()

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )

        // Feature: bedtime nudge
        bedtimeNudgeManager.onNudge = { [weak self] in
            SoundPlayer.playBedtime()
            self?.notificationManager.showBedtime()
        }
        if settings.bedtimeNudge {
            bedtimeNudgeManager.start()
        }

        NSApp.setActivationPolicy(.accessory)
    }

    public func applicationWillTerminate(_ notification: Notification) {
        // Show the day's summary on quit, unless the end-of-day alert already did
        let now = Date()
        if settings.endOfDayAlert && !isMuted(at: now) && !endOfDayManager.hasFired(on: now) {
            fireDailyStatsSummaryIfNeeded(now: now)
        }

        bedtimeNudgeManager.stop()
        chimeTimer?.cancel()
        chimeTimer = nil
        menuUpdateTimer?.invalidate()
        menuUpdateTimer = nil
        pomodoroTimer?.invalidate()
        pomodoroTimer = nil
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        SoundPlayer.cleanup()
    }

    private func rebuildMenu() {
        statusItem.menu = AppMenuBuilder.makeMenu(
            target: self,
            now: Date(),
            settings: settings,
            muteUntil: muteUntil,
            pomodoroSession: pomodoroSession,
            launchAtLoginEnabled: isLaunchAtLoginEnabled(),
            dailyStats: dailyStats
        )
        // Keeps the menu bar count right after midnight
        updateMenuBarTitle()
    }

    @objc func muteForHour() {
        muteUntil = Date().addingTimeInterval(3600)
        rebuildMenu()
    }

    @objc func unmute() {
        muteUntil = nil
        rebuildMenu()
    }

    @objc func startPomodoro() {
        pomodoroSession.startWork()
        updateMenuBarTitle()
        startPomodoroTimer()
        rebuildMenu()
    }

    @objc func stopPomodoro() {
        pomodoroTimer?.invalidate()
        pomodoroTimer = nil
        pomodoroSession.stop()
        updateMenuBarTitle()
        rebuildMenu()
    }

    @objc func skipBreak() {
        pomodoroTimer?.invalidate()
        pomodoroSession.skipBreak()
        updateMenuBarTitle()
        startPomodoroTimer()
        rebuildMenu()
    }

    private func startPomodoroTimer() {
        pomodoroTimer?.invalidate()
        pomodoroTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.tickPomodoro()
        }
    }

    private func tickPomodoro() {
        if let transition = pomodoroSession.tick(now: Date()) {
            pomodoroTimer?.invalidate()
            handlePomodoroTransition(transition)
        } else {
            updateMenuBarTitle()
        }
    }

    private func handlePomodoroTransition(_ transition: PomodoroTransition) {
        SoundPlayer.playPomodoro()

        switch transition {
        case .startedShortBreak:
            // A work session just finished — record it in daily stats
            dailyStats.incrementPomodoro(for: shiftDay(for: Date()))
            notificationManager.showPomodoro(message: "Work done. Take a short break.")
        case .startedLongBreak:
            // A work session just finished — record it in daily stats
            dailyStats.incrementPomodoro(for: shiftDay(for: Date()))
            notificationManager.showPomodoro(message: "Work done. Take a long break.")
        case .startedWork:
            notificationManager.showPomodoro(message: "Break over. Time to focus.")
        }

        startPomodoroTimer()
        updateMenuBarTitle()
        rebuildMenu()
    }

    private func updateMenuBarTitle() {
        guard let button = statusItem.button else { return }
        let totalDailyPomodoros = dailyStats.pomodoroCount(for: shiftDay(for: Date()))

        if pomodoroSession.isActive {
            let mins = pomodoroSession.secondsLeft / 60
            let secs = pomodoroSession.secondsLeft % 60
            // Feature 2: show completed count alongside the timer when a session is active
            let countSuffix = totalDailyPomodoros > 0 ? " (\(totalDailyPomodoros))" : ""
            button.title = String(format: "%@ %d:%02d%@", pomodoroSession.menuEmoji, mins, secs, countSuffix)
        } else if totalDailyPomodoros > 0 {
            // Feature 2: show completed count in the bell title when idle but some pomodoros done today
            button.title = "🔔 🍅\(totalDailyPomodoros)"
        } else {
            button.title = "🔔"
        }
    }

    private func isLaunchAtLoginEnabled() -> Bool {
        SMAppService.mainApp.status == .enabled
    }

    @objc func toggleLaunchAtLogin() {
        do {
            if isLaunchAtLoginEnabled() {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSLog("Failed to toggle launch at login: %@", String(describing: error))
        }

        rebuildMenu()
    }

    @objc func toggleChime() {
        settings.enabled.toggle()
        settings.save()
        rebuildMenu()
    }

    @objc func toggleEndOfDayAlert() {
        settings.endOfDayAlert.toggle()
        settings.save()
        rebuildMenu()
    }

    @objc func toggleBedtimeNudge() {
        settings.bedtimeNudge.toggle()
        settings.save()
        if settings.bedtimeNudge {
            bedtimeNudgeManager.start()
        } else {
            bedtimeNudgeManager.stop()
        }
        rebuildMenu()
    }

    @objc func openSettings() {
        settingsWindowController.show()
    }

    @objc func testSound() {
        SoundPlayer.playChime()
        notificationManager.showChime(at: Date())
    }

    private func startChimeTimer() {
        chimeTimer?.cancel()

        let timer = DispatchSource.makeTimerSource(queue: .main)
        let delay = max(0, ChimeSchedule.nextMinute(after: Date()).timeIntervalSinceNow)
        timer.schedule(wallDeadline: .now() + delay, repeating: .seconds(30))
        timer.setEventHandler { [weak self] in
            self?.checkAndPlayChime()
        }
        timer.resume()
        chimeTimer = timer

        checkAndPlayChime()
    }

    private func startMenuUpdateTimer() {
        menuUpdateTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            self?.rebuildMenu()
        }
    }

    private func checkAndPlayChime() {
        let now = Date()

        guard settings.enabled else { return }

        let muted = isMuted(at: now)
        checkEndOfDay(now: now, muted: muted)
        guard !muted else { return }

        guard ChimeSchedule.shouldChime(now: now, settings: settings) else { return }

        let key = ChimeSchedule.chimeKey(for: now)
        guard lastPlayedChimeKey != key else { return }

        lastPlayedChimeKey = key

        // Feature 4: record work start on first chime of the day
        dailyStats.recordWorkStartIfNeeded(now: now, day: shiftDay(for: now))

        SoundPlayer.playChime()
        notificationManager.showChime(at: now)
        rebuildMenu()
    }

    private func isMuted(at now: Date) -> Bool {
        muteUntil.map { $0 > now } ?? false
    }

    private func shiftDay(for date: Date) -> Date {
        ChimeSchedule.shiftDay(for: date, settings: settings)
    }

    /// Fires the end-of-day sound, notification and summary once. While muted it stays silent.
    private func checkEndOfDay(now: Date, muted: Bool) {
        guard settings.endOfDayAlert, endOfDayManager.shouldFireEndOfDay(now: now, settings: settings) else { return }
        endOfDayManager.markFired(now: now)
        guard !muted else { return }
        SoundPlayer.playEndOfDay()
        notificationManager.showEndOfDay()
        fireDailyStatsSummaryIfNeeded(now: now)
    }

    /// Feature 4: fire the daily stats summary notification.
    private func fireDailyStatsSummaryIfNeeded(now: Date) {
        let day = shiftDay(for: now)
        // Hours stop counting when the work window ends
        let end = min(now, ChimeSchedule.shiftEnd(forShiftDay: day, settings: settings))
        // Only show if there is something to report (worked at least a bit)
        guard dailyStats.workedHours(day: day, until: end) > 0 || dailyStats.pomodoroCount(for: day) > 0 else { return }
        notificationManager.showDailyStats(summary: dailyStats.summaryString(day: day, until: end))
    }

    @objc private func handleWake() {
        if let transition = pomodoroSession.resync(now: Date()) {
            handlePomodoroTransition(transition)
        } else {
            updateMenuBarTitle()
            rebuildMenu()
        }

        startChimeTimer()
        checkAndPlayChime()
    }
}
