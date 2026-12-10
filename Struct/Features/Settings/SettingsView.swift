import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    let onSyncTriggered: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query private var allTasks: [PlannerTask]

    @State private var preferences = AppPreferences.shared
    @State private var audioHaptics = AudioHapticEngine.shared
    @State private var exportDocument: PlannerBackupDocument?
    @State private var showExporter = false
    @State private var backups: [URL] = BackupExportService.listLocalBackups()
    @State private var statusBanner: String?

    var body: some View {
        NavigationStack {
            List {
                Section("Customization") {
                    Picker("Timeline Layout", selection: $preferences.densityMode) {
                        ForEach(TimelineDensityMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }

                    Picker("Typography", selection: $preferences.fontStyle) {
                        ForEach(AppFontStyle.allCases) { style in
                            Text(style.displayName).tag(style)
                        }
                    }

                    Picker("Default Accent", selection: $preferences.defaultColorToken) {
                        ForEach(TaskPaletteColor.allCases) { palette in
                            Text(palette.displayName).tag(palette.rawValue)
                        }
                    }

                    Toggle("Sound Effects", isOn: $audioHaptics.soundEffectsEnabled)
                    Toggle("Haptic Feedback", isOn: $audioHaptics.hapticsEnabled)
                }

                Section("Planning & Energy") {
                    Toggle("Energy Monitor", isOn: $preferences.energyMonitorEnabled)
                    if preferences.energyMonitorEnabled {
                        Stepper("Daily Energy Limit: \(preferences.dailyEnergyLimit) pts", value: $preferences.dailyEnergyLimit, in: 30...250, step: 10)
                    }
                    Toggle("Morning Planning Reminder", isOn: $preferences.morningPlanningEnabled)
                    Toggle("Overdue Nudge (>3 unfinished)", isOn: $preferences.overdueNudgeEnabled)
                }

                Section {
                    Toggle("Import Apple Calendar", isOn: $preferences.importCalendarsEnabled)
                        .onChange(of: preferences.importCalendarsEnabled) { _, enabled in
                            if enabled {
                                Task {
                                    _ = await EventKitImporter.shared.requestCalendarAccess()
                                    onSyncTriggered()
                                }
                            }
                        }

                    Toggle("Import Apple Reminders", isOn: $preferences.importRemindersEnabled)
                        .onChange(of: preferences.importRemindersEnabled) { _, enabled in
                            if enabled {
                                Task {
                                    _ = await EventKitImporter.shared.requestRemindersAccess()
                                    onSyncTriggered()
                                }
                            }
                        }

                    Button("Sync Calendars & Reminders Now") {
                        onSyncTriggered()
                        statusBanner = "Synced external calendars & reminders."
                    }
                } header: {
                    Text("Apple Integrations")
                } footer: {
                    Text("One-way import only: external events appear on your timeline and can be hidden locally without changing your source calendars.")
                }

                Section("Backups & Data") {
                    Button("Export Data as JSON") {
                        if let data = try? BackupExportService.makeExportData(from: allTasks) {
                            exportDocument = PlannerBackupDocument(data: data)
                            showExporter = true
                        }
                    }

                    Button("Create Local Backup Now") {
                        BackupExportService.writeDailyBackupIfNeeded(tasks: allTasks, retentionCount: preferences.backupRetentionCount)
                        backups = BackupExportService.listLocalBackups()
                        statusBanner = "Saved daily backup snapshot."
                    }

                    if !backups.isEmpty {
                        ForEach(backups, id: \.self) { url in
                            Button("Restore \(url.lastPathComponent)") {
                                try? BackupExportService.restoreBackup(from: url, into: modelContext)
                                statusBanner = "Restored backup."
                            }
                        }
                    }
                }

                Section("Setup") {
                    Button("Replay Onboarding Flow") {
                        preferences.hasCompletedOnboarding = false
                    }
                }

                if let statusBanner {
                    Section {
                        Text(statusBanner)
                            .structText(.caption, weight: .semibold)
                            .foregroundStyle(TaskColorStyle(token: preferences.defaultColorToken).badgeColor)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(StructTheme.paperCanvas.ignoresSafeArea())
            .navigationTitle("Settings")
            .fileExporter(
                isPresented: $showExporter,
                document: exportDocument,
                contentType: .json,
                defaultFilename: "struct-backup-\(DayKeyFormatter.string(from: Date()))"
            ) { _ in }
        }
    }
}
