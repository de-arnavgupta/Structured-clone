import SwiftData
import SwiftUI

struct InboxView: View {
    let dragCoordinator: SpatialDragCoordinator
    let onCreateInboxTask: () -> Void
    let onEditTask: (PlannerTask) -> Void
    let onDropComplete: ((ActiveDragPayload, DragDropTarget)) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    @Query(sort: \PlannerTask.createdAt, order: .reverse) private var allTasks: [PlannerTask]
    @State private var quickCaptureText = ""

    private var preferences: AppPreferences { .shared }

    private var inboxTasks: [PlannerTask] {
        allTasks.filter { $0.isInbox && !$0.isHiddenLocally }
    }

    var body: some View {
        let accent = TaskColorStyle(token: preferences.defaultColorToken).badgeColor

        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Inbox")
                        .structText(.title2, weight: .bold)
                        .foregroundStyle(StructTheme.inkPrimary)
                    Text("Capture freely now, drag onto your timeline later")
                        .structText(.caption)
                        .foregroundStyle(StructTheme.inkSecondary)
                }
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 10)

            // Quick Capture Bar
            HStack(spacing: 10) {
                Image(systemName: "tray.and.arrow.down.fill")
                    .foregroundStyle(accent)
                TextField("Quick capture to Inbox...", text: $quickCaptureText)
                    .structText(.body)
                    .submitLabel(.done)
                    .onSubmit { quickAdd() }

                if !quickCaptureText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button {
                        quickAdd()
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(accent)
                    }
                }
            }
            .padding(14)
            .background(StructTheme.elevatedSurface, in: .rect(cornerRadius: 18, style: .continuous))
            .padding(.horizontal, 18)
            .padding(.bottom, 10)

            if inboxTasks.isEmpty {
                Spacer()
                ContentUnavailableView {
                    Label("Inbox is clear", systemImage: "tray")
                        .foregroundStyle(accent)
                } description: {
                    Text("Jot down untimed tasks here or drag scheduled tasks down to the Inbox icon to unschedule them.")
                        .structText(.subheadline)
                } actions: {
                    Button("Add Task to Inbox") {
                        onCreateInboxTask()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(accent)
                }
                Spacer()
            } else {
                List {
                    ForEach(inboxTasks) { task in
                        let style = TaskColorStyle(token: task.colorToken)
                        HStack(spacing: 12) {
                            Circle()
                                .fill(style.badgeColor)
                                .frame(width: 36, height: 36)
                                .overlay {
                                    Image(systemName: task.iconName)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(.white)
                                }

                            VStack(alignment: .leading, spacing: 2) {
                                Text(task.title)
                                    .structText(.body, weight: .semibold)
                                    .foregroundStyle(task.isCompleted ? StructTheme.inkSecondary : StructTheme.inkPrimary)
                                    .strikethrough(task.isCompleted, color: StructTheme.inkSecondary)

                                if !task.sortedSubtasks.isEmpty {
                                    Text("\(task.sortedSubtasks.count) subtasks")
                                        .structText(.caption2)
                                        .foregroundStyle(StructTheme.inkSecondary)
                                }
                            }

                            Spacer()

                            Button {
                                StructMotion.run(StructMotion.snappy, reduceMotion: reduceMotion) {
                                    task.isCompleted.toggle()
                                    try? modelContext.save()
                                }
                                if task.isCompleted {
                                    AudioHapticEngine.shared.playCompletionFeedback()
                                } else {
                                    AudioHapticEngine.shared.playSelectionTick()
                                }
                            } label: {
                                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 22))
                                    .foregroundStyle(task.isCompleted ? style.badgeColor : StructTheme.inkTertiary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(12)
                        .background(
                            style.cardBackground(colorScheme: colorScheme, isCompleted: task.isCompleted),
                            in: .rect(cornerRadius: 18, style: .continuous)
                        )
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 5, leading: 18, bottom: 5, trailing: 18))
                        .contentShape(Rectangle())
                        .onTapGesture {
                            onEditTask(task)
                        }
                        .swipeActions(edge: .leading, allowsFullSwipe: true) {
                            Button {
                                StructMotion.run(StructMotion.snappy, reduceMotion: reduceMotion) {
                                    task.isCompleted.toggle()
                                    try? modelContext.save()
                                }
                                AudioHapticEngine.shared.playCompletionFeedback()
                            } label: {
                                Label(task.isCompleted ? "Undo" : "Done", systemImage: "checkmark")
                            }
                            .tint(style.badgeColor)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                modelContext.delete(task)
                                try? modelContext.save()
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }

                            Button {
                                task.dayKey = DayKeyFormatter.string(from: Date())
                                task.startMinuteOfDay = TimelineLayoutEngine.snap(minute: DayKeyFormatter.minuteOfDay(from: Date()))
                                try? modelContext.save()
                                AudioHapticEngine.shared.playSelectionTick()
                            } label: {
                                Label("Today", systemImage: "calendar")
                            }
                            .tint(TaskPaletteColor.sky.baseColor)
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .background(StructTheme.paperCanvas)
    }

    private func quickAdd() {
        let trimmed = quickCaptureText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let task = PlannerTask(
            title: trimmed,
            iconName: IconSuggestionEngine.suggestSymbol(for: trimmed),
            colorToken: preferences.defaultColorToken,
            dayKey: nil,
            startMinuteOfDay: nil,
            durationMinutes: 15
        )
        modelContext.insert(task)
        try? modelContext.save()
        quickCaptureText = ""
        AudioHapticEngine.shared.playCompletionFeedback()
    }
}
