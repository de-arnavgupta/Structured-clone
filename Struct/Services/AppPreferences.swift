import Foundation
import Observation

@MainActor
@Observable
final class AppPreferences {
    static let shared = AppPreferences()

    private let defaults = SharedContainer.sharedDefaults

    var hasCompletedOnboarding: Bool {
        get { defaults.bool(forKey: "hasCompletedOnboarding") }
        set { defaults.set(newValue, forKey: "hasCompletedOnboarding") }
    }

    var densityMode: TimelineDensityMode {
        get { TimelineDensityMode(rawValue: defaults.string(forKey: "densityMode") ?? "") ?? .full }
        set { defaults.set(newValue.rawValue, forKey: "densityMode") }
    }

    var fontStyle: AppFontStyle {
        get { AppFontStyle(rawValue: defaults.string(forKey: "fontStyle") ?? "") ?? .rounded }
        set { defaults.set(newValue.rawValue, forKey: "fontStyle") }
    }

    var defaultColorToken: String {
        get { defaults.string(forKey: "defaultColorToken") ?? TaskPaletteColor.coral.rawValue }
        set { defaults.set(newValue, forKey: "defaultColorToken") }
    }

    var energyMonitorEnabled: Bool {
        get { defaults.object(forKey: "energyMonitorEnabled") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "energyMonitorEnabled") }
    }

    var dailyEnergyLimit: Int {
        get {
            let v = defaults.integer(forKey: "dailyEnergyLimit")
            return v > 0 ? v : 100
        }
        set { defaults.set(max(20, newValue), forKey: "dailyEnergyLimit") }
    }

    var morningPlanningEnabled: Bool {
        get { defaults.object(forKey: "morningPlanningEnabled") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "morningPlanningEnabled") }
    }

    var overdueNudgeEnabled: Bool {
        get { defaults.object(forKey: "overdueNudgeEnabled") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "overdueNudgeEnabled") }
    }

    var importCalendarsEnabled: Bool {
        get { defaults.bool(forKey: "importCalendarsEnabled") }
        set { defaults.set(newValue, forKey: "importCalendarsEnabled") }
    }

    var importRemindersEnabled: Bool {
        get { defaults.bool(forKey: "importRemindersEnabled") }
        set { defaults.set(newValue, forKey: "importRemindersEnabled") }
    }

    var durationPresets: [Int] {
        get {
            let stored = defaults.array(forKey: "durationPresets") as? [Int]
            return (stored?.isEmpty == false) ? stored! : [15, 30, 45, 60, 90, 120]
        }
        set { defaults.set(newValue, forKey: "durationPresets") }
    }

    var savedCustomHexColors: [String] {
        get { defaults.stringArray(forKey: "savedCustomHexColors") ?? [] }
        set { defaults.set(Array(newValue.prefix(12)), forKey: "savedCustomHexColors") }
    }

    var backupRetentionCount: Int {
        get {
            let v = defaults.integer(forKey: "backupRetentionCount")
            return v > 0 ? v : 7
        }
        set { defaults.set(max(1, min(30, newValue)), forKey: "backupRetentionCount") }
    }

    var wakeMinuteOfDay: Int {
        get {
            let v = defaults.object(forKey: "wakeMinuteOfDay") as? Int
            return v ?? 450 // 07:30
        }
        set { defaults.set(newValue, forKey: "wakeMinuteOfDay") }
    }

    var sleepMinuteOfDay: Int {
        get {
            let v = defaults.object(forKey: "sleepMinuteOfDay") as? Int
            return v ?? 1380 // 23:00
        }
        set { defaults.set(newValue, forKey: "sleepMinuteOfDay") }
    }

    private init() {}
}
