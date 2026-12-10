import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct PlannerBackupPayload: Codable, Sendable {
    struct SubtaskDTO: Codable, Sendable {
        let id: UUID
        let title: String
        let isCompleted: Bool
        let sortOrder: Int
    }

    struct TaskDTO: Codable, Sendable {
        let id: UUID
        let title: String
        let notes: String
        let iconName: String
        let colorToken: String
        let dayKey: String?
        let startMinuteOfDay: Int?
        let durationMinutes: Int
        let isCompleted: Bool
        let isAllDay: Bool
        let isBookendAnchor: Bool
        let recurrenceRaw: String
        let energyImpactRaw: String
        let alertOffsets: [Int]
        let alertAtEnd: Bool
        let subtasks: [SubtaskDTO]
    }

    let exportedAt: Date
    let appVersion: String
    let tasks: [TaskDTO]
}

struct PlannerBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

enum BackupExportService {
    @MainActor
    static func makeExportData(from tasks: [PlannerTask]) throws -> Data {
        let dtos = tasks.filter { !$0.isExternal }.map { task in
            PlannerBackupPayload.TaskDTO(
                id: task.id,
                title: task.title,
                notes: task.notes,
                iconName: task.iconName,
                colorToken: task.colorToken,
                dayKey: task.dayKey,
                startMinuteOfDay: task.startMinuteOfDay,
                durationMinutes: task.durationMinutes,
                isCompleted: task.isCompleted,
                isAllDay: task.isAllDay,
                isBookendAnchor: task.isBookendAnchor,
                recurrenceRaw: task.recurrenceRaw,
                energyImpactRaw: task.energyImpactRaw,
                alertOffsets: task.alertOffsets,
                alertAtEnd: task.alertAtEnd,
                subtasks: task.sortedSubtasks.map {
                    PlannerBackupPayload.SubtaskDTO(id: $0.id, title: $0.title, isCompleted: $0.isCompleted, sortOrder: $0.sortOrder)
                }
            )
        }
        let payload = PlannerBackupPayload(exportedAt: Date(), appVersion: "1.0", tasks: dtos)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(payload)
    }

    @MainActor
    static func writeDailyBackupIfNeeded(tasks: [PlannerTask], retentionCount: Int = 7) {
        guard let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let backupsDir = docs.appendingPathComponent("Backups", isDirectory: true)
        try? FileManager.default.createDirectory(at: backupsDir, withIntermediateDirectories: true)

        let fileName = "struct-backup-\(DayKeyFormatter.string(from: Date())).json"
        let targetURL = backupsDir.appendingPathComponent(fileName)
        guard !FileManager.default.fileExists(atPath: targetURL.path) else { return }

        if let data = try? makeExportData(from: tasks) {
            try? data.write(to: targetURL, options: [.atomic])
            pruneOldBackups(in: backupsDir, retentionCount: retentionCount)
        }
    }

    static func listLocalBackups() -> [URL] {
        guard let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return [] }
        let backupsDir = docs.appendingPathComponent("Backups", isDirectory: true)
        let files = (try? FileManager.default.contentsOfDirectory(at: backupsDir, includingPropertiesForKeys: [.creationDateKey])) ?? []
        return files.filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    @MainActor
    static func restoreBackup(from url: URL, into context: ModelContext) throws {
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let payload = try decoder.decode(PlannerBackupPayload.self, from: data)

        let existing = (try? context.fetch(FetchDescriptor<PlannerTask>())) ?? []
        for task in existing where !task.isExternal {
            context.delete(task)
        }

        for dto in payload.tasks {
            let restored = PlannerTask(
                id: dto.id,
                title: dto.title,
                notes: dto.notes,
                iconName: dto.iconName,
                colorToken: dto.colorToken,
                dayKey: dto.dayKey,
                startMinuteOfDay: dto.startMinuteOfDay,
                durationMinutes: dto.durationMinutes,
                isCompleted: dto.isCompleted,
                isAllDay: dto.isAllDay,
                isBookendAnchor: dto.isBookendAnchor,
                recurrence: RecurrenceFrequency(rawValue: dto.recurrenceRaw) ?? .none,
                energyImpact: EnergyImpact(rawValue: dto.energyImpactRaw) ?? .neutral,
                alertOffsets: dto.alertOffsets,
                alertAtEnd: dto.alertAtEnd
            )
            for sub in dto.subtasks {
                let s = TaskSubtask(id: sub.id, title: sub.title, isCompleted: sub.isCompleted, sortOrder: sub.sortOrder)
                restored.subtasks.append(s)
            }
            context.insert(restored)
        }
        try context.save()
    }

    private static func pruneOldBackups(in directory: URL, retentionCount: Int) {
        let files = ((try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
        if files.count > retentionCount {
            for file in files.dropFirst(retentionCount) {
                try? FileManager.default.removeItem(at: file)
            }
        }
    }
}
