import Foundation
import Combine

public final class SettingsViewModel: ObservableObject {
    @Published public var enabledDays: [Bool]
    @Published public var startHour: Int
    @Published public var endHour: Int
    @Published public var frequencyMinutes: Int

    public init(settings: ChimeSettings) {
        enabledDays = settings.enabledDays
        startHour = settings.startHour
        endHour = settings.endHour
        frequencyMinutes = settings.frequencyMinutes
    }

    /// The same start and end hour would never chime.
    public var hoursAreValid: Bool { startHour != endHour }

    public func save(to settings: ChimeSettings) {
        guard hoursAreValid else { return }
        settings.enabledDays = enabledDays
        settings.startHour = startHour
        settings.endHour = endHour
        settings.frequencyMinutes = frequencyMinutes
        settings.save()
    }
}
