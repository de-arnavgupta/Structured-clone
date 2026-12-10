import SwiftData
import SwiftUI

struct ReplanSheetView: View {
    let selectedTargetDate: Date

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \PlannerTask.createdAt) private var allTasks: [PlannerTask]

    @State private var cardOffset: CGSize = .zero
    @State private var customRescheduleDate = Date()
    @State private var showDatePicker = false

    private var pendingTasks: [PlannerTask] {
        TimelineLayoutEngine.pastIncompleteTasks(from: allTasks)
    }

    var body: some View {
        let accent = TaskColorStyle(token: AppPreferences.shared.defaultColorToken).badgeColor

        NavigationStack {
            VStack(spacing: 20) {
                if let current = pendingTasks.first {
                    Text("\(pendingTasks.count) remaining to gently sort")
                        .structText(.subheadline, weight: .medium)
                        .foregroundStyle(StructTheme.inkSecondary)

                    replanCard(for: current)
                        .offset(cardOffset)
                        .rotationEffect(.degrees(Double(cardOffset.width) * 0.04))
                        .gesture(
                            DragGesture()
                                .onChanged { value in
                                    cardOffset = value.translation
                                }
                                .onEnded { value in
                                    if value.translation.width > 110 {
                                        moveToToday(current)
                                    } else if value.translation.width < -110 {
                                        moveToInbox(current)
                                    } else {
                                        StructMotion.run(StructMotion.bouncy, reduceMotion: reduceMotion) {
                                            cardOffset = .zero
                                        }
                                    }
                                }
                        )

                    Text("Swipe right for Today · Swipe left for Inbox")
                        .structText(.caption)
                        .foregroundStyle(StructTheme.inkTertiary)

                    // Accessible Explicit Action Buttons
                    VStack(spacing: 10) {
                        HStack(spacing: 10) {
                            actionButton(title: "Mark Done", icon: "checkmark.circle.fill", color: TaskPaletteColor.sage.baseColor) {
                                markDone(current)
                            }
                            actionButton(title: "Move to Today", icon: "calendar", color: accent) {
                                moveToToday(current)
                            }
                        }
                        HStack(spacing: 10) {
                            actionButton(title: "To Inbox", icon: "tray.and.arrow.down.fill", color: TaskPaletteColor.sky.baseColor) {
                                moveToInbox(current)
                            }
                            actionButton(title: "Pick Day", icon: "calendar.badge.plus", color: TaskPaletteColor.lavender.baseColor) {
                                showDatePicker = true
                            }
                        }
                        Button(role: .destructive) {
                            deleteTask(current)
                        } label: {
                            Text("Let It Go (Delete)")
                                .structText(.subheadline, weight: .semibold)
                                .foregroundStyle(StructTheme.destructiveRed)
                                .padding(.vertical, 8)
                        }
                    }
                    .padding(.horizontal, 20)

                    if showDatePicker {
                        VStack(spacing: 10) {
                            DatePicker("Choose Date", selection: $customRescheduleDate, displayedComponents: .date)
                                .datePickerStyle(.compact)
                            Button("Move Here") {
                                current.dayKey = DayKeyFormatter.string(from: customRescheduleDate)
                                try? modelContext.save()
                                showDatePicker = false
                                AudioHapticEngine.shared.playCompletionFeedback()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(accent)
                        }
                        .padding(14)
                        .background(StructTheme.elevatedSurface, in: .rect(cornerRadius: 18, style: .continuous))
                        .padding(.horizontal, 20)
                    }
                } else {
                    Spacer()
                    Image(systemName: "sparkles")
                        .font(.system(size: 52))
                        .foregroundStyle(accent)
                    Text("All caught up!")
                        .structText(.title2, weight: .bold)
                        .foregroundStyle(StructTheme.inkPrimary)
                    Text("Every missed block has found a home. Enjoy your fresh slate.")
                        .structText(.subheadline)
                        .foregroundStyle(StructTheme.inkSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                    Spacer()
                    Button("Back to Timeline") {
                        dismiss()
                    }
                    .structText(.headline, weight: .semibold)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(accent, in: .rect(cornerRadius: 18, style: .continuous))
                    .padding(.horizontal, 24)
                }

                Spacer(minLength: 8)
            }
            .padding(.top, 12)
            .background(StructTheme.paperCanvas.ignoresSafeArea())
            .navigationTitle("Replan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func replanCard(for task: PlannerTask) -> some View {
        let style = TaskColorStyle(token: task.colorToken)
        return VStack(spacing: 14) {
            Circle()
                .fill(style.badgeColor)
                .frame(width: 58, height: 58)
                .overlay {
                    Image(systemName: task.iconName)
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(.white)
                }

            Text(task.title)
                .structText(.title2, weight: .bold)
                .foregroundStyle(StructTheme.inkPrimary)
                .multilineTextAlignment(.center)

            if let dayKey = task.dayKey, let oldDate = DayKeyFormatter.date(from: dayKey) {
                Text("Planned for \(oldDate.formatted(date: .abbreviated, time: .omitted)) · \(DayKeyFormatter.formatDuration(minutes: task.durationMinutes))")
                    .structText(.subheadline, monospacedDigits: true)
                    .foregroundStyle(StructTheme.inkSecondary)
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(
            style.cardBackground(colorScheme: colorScheme, isCompleted: false),
            in: .rect(cornerRadius: 26, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(style.cardBorder(colorScheme: colorScheme, isCompleted: false), lineWidth: 1.2)
        )
        .padding(.horizontal, 24)
    }

    private func actionButton(title: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button {
            action()
        } label: {
            Label(title, systemImage: icon)
                .structText(.subheadline, weight: .semibold)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(color, in: .rect(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func markDone(_ task: PlannerTask) {
        StructMotion.run(StructMotion.snappy, reduceMotion: reduceMotion) {
            task.isCompleted = true
            try? modelContext.save()
            cardOffset = .zero
        }
        AudioHapticEngine.shared.playCompletionFeedback()
    }

    private func moveToToday(_ task: PlannerTask) {
        StructMotion.run(StructMotion.snappy, reduceMotion: reduceMotion) {
            task.dayKey = DayKeyFormatter.string(from: selectedTargetDate)
            try? modelContext.save()
            cardOffset = .zero
        }
        AudioHapticEngine.shared.playSelectionTick()
    }

    private func moveToInbox(_ task: PlannerTask) {
        StructMotion.run(StructMotion.snappy, reduceMotion: reduceMotion) {
            task.dayKey = nil
            task.startMinuteOfDay = nil
            task.isAllDay = false
            try? modelContext.save()
            cardOffset = .zero
        }
        AudioHapticEngine.shared.playSelectionTick()
    }

    private func deleteTask(_ task: PlannerTask) {
        StructMotion.run(StructMotion.snappy, reduceMotion: reduceMotion) {
            modelContext.delete(task)
            try? modelContext.save()
            cardOffset = .zero
        }
        AudioHapticEngine.shared.playSelectionTick()
    }
}
