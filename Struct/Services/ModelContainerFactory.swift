import Foundation
import SwiftData

enum ModelContainerFactory {
    static func makeModelContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema([PlannerTask.self, TaskSubtask.self])
        if inMemory {
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            return try ModelContainer(for: schema, configurations: [config])
        }

        if let groupURL = SharedContainer.appGroupContainerURL() {
            let storeURL = groupURL.appendingPathComponent("Struct.sqlite")
            let config = ModelConfiguration(schema: schema, url: storeURL)
            return try ModelContainer(for: schema, configurations: [config])
        }

        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        return try ModelContainer(for: schema, configurations: [config])
    }
}
