import Foundation

nonisolated enum SharedContainer {
    static let appGroupIdentifier = "group.com.arnavgupta.struct.shared"

    static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: appGroupIdentifier) ?? .standard
    }

    static func appGroupContainerURL() -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier)
    }
}
