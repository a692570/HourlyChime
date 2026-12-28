import Cocoa
import SwiftUI

final class SettingsWindowController {
    private var window: NSWindow?
    private let settings: ChimeSettings

    init(settings: ChimeSettings) {
        self.settings = settings
    }

    func show() {
        if window == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 340, height: 180),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "Hourly Chime"
            window.center()
            window.isReleasedWhenClosed = false
            self.window = window
        }

        // Load the current values each time, not the ones from the first time it opened
        if window?.isVisible == false {
            let viewModel = SettingsViewModel(settings: settings)
            window?.contentView = NSHostingView(rootView: SettingsView(viewModel: viewModel, settings: settings))
        }

        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
