import Foundation
import Observation

@MainActor
@Observable
final class AppPreferences {
    static let shared = AppPreferences()

    private let defaults = SharedContainer.sharedDefaults

    var hasCompletedOnboarding: Bool {
        didSet { defaults.set(hasCompletedOnboarding, forKey: "hasCompletedOnboarding") }
    }

    var densityMode: TimelineDensityMode {
        didSet { defaults.set(densityMode.rawValue, forKey: "densityMode") }
    }

    var fontStyle: AppFontStyle {
        didSet { defaults.set(fontStyle.rawValue, forKey: "fontStyle") }
    }

    var defaultColorToken: String {
        didSet { defaults.set(defaultColorToken, forKey: "defaultColorToken") }
    }

    var energyMonitorEnabled: Bool {
        didSet { defaults.set(energyMonitorEnabled, forKey: "energyMonitorEnabled") }
    }

    var dailyEnergyLimit: Int {
        didSet {
            let clamped = max(20, dailyEnergyLimit)
            if clamped != dailyEnergyLimit {
                dailyEnergyLimit = clamped
                return
            }
            defaults.set(clamped, forKey: "dailyEnergyLimit")
        }
    }

    var morningPlanningEnabled: Bool {
        didSet { defaults.set(morningPlanningEnabled, forKey: "morningPlanningEnabled") }
    }

    var overdueNudgeEnabled: Bool {
        didSet { defaults.set(overdueNudgeEnabled, forKey: "overdueNudgeEnabled") }
    }

    var importCalendarsEnabled: Bool {
        didSet { defaults.set(importCalendarsEnabled, forKey: "importCalendarsEnabled") }
    }

    var importRemindersEnabled: Bool {
        didSet { defaults.set(importRemindersEnabled, forKey: "importRemindersEnabled") }
    }

    var durationPresets: [Int] {
        didSet { defaults.set(durationPresets, forKey: "durationPresets") }
    }

    var savedCustomHexColors: [String] {
        didSet {
            let capped = Array(savedCustomHexColors.prefix(12))
            if capped != savedCustomHexColors {
                savedCustomHexColors = capped
                return
            }
            defaults.set(capped, forKey: "savedCustomHexColors")
        }
    }

    var backupRetentionCount: Int {
        didSet {
            let clamped = max(1, min(30, backupRetentionCount))
            if clamped != backupRetentionCount {
                backupRetentionCount = clamped
                return
            }
            defaults.set(clamped, forKey: "backupRetentionCount")
        }
    }

    var wakeMinuteOfDay: Int {
        didSet { defaults.set(wakeMinuteOfDay, forKey: "wakeMinuteOfDay") }
    }

    var sleepMinuteOfDay: Int {
        didSet { defaults.set(sleepMinuteOfDay, forKey: "sleepMinuteOfDay") }
    }

    private init() {
        self.hasCompletedOnboarding = defaults.bool(forKey: "hasCompletedOnboarding")
        self.densityMode = TimelineDensityMode(rawValue: defaults.string(forKey: "densityMode") ?? "") ?? .full
        self.fontStyle = AppFontStyle(rawValue: defaults.string(forKey: "fontStyle") ?? "") ?? .rounded
        self.defaultColorToken = defaults.string(forKey: "defaultColorToken") ?? TaskPaletteColor.coral.rawValue
        self.energyMonitorEnabled = defaults.object(forKey: "energyMonitorEnabled") as? Bool ?? true

        let storedLimit = defaults.integer(forKey: "dailyEnergyLimit")
        self.dailyEnergyLimit = storedLimit > 0 ? storedLimit : 100

        self.morningPlanningEnabled = defaults.object(forKey: "morningPlanningEnabled") as? Bool ?? true
        self.overdueNudgeEnabled = defaults.object(forKey: "overdueNudgeEnabled") as? Bool ?? true
        self.importCalendarsEnabled = defaults.bool(forKey: "importCalendarsEnabled")
        self.importRemindersEnabled = defaults.bool(forKey: "importRemindersEnabled")

        let storedPresets = defaults.array(forKey: "durationPresets") as? [Int]
        self.durationPresets = (storedPresets?.isEmpty == false) ? storedPresets! : [15, 30, 45, 60, 90, 120]

        self.savedCustomHexColors = defaults.stringArray(forKey: "savedCustomHexColors") ?? []

        let storedRetention = defaults.integer(forKey: "backupRetentionCount")
        self.backupRetentionCount = storedRetention > 0 ? storedRetention : 7

        self.wakeMinuteOfDay = defaults.object(forKey: "wakeMinuteOfDay") as? Int ?? 450
        self.sleepMinuteOfDay = defaults.object(forKey: "sleepMinuteOfDay") as? Int ?? 1380
    }
}
