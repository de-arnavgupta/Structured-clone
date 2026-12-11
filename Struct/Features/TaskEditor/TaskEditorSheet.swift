import Foundation
import SwiftData
import SwiftUI

private enum TaskScheduleMode: String, CaseIterable, Identifiable {
    case timeline = "Timeline"
    case allDay = "All-Day"
    case inbox = "Inbox"

    var id: String { rawValue }
}

struct TaskEditorSheet: View {
    let presentation: TaskEditorPresentation

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @Query private var allTasks: [PlannerTask]

    @State private var title = ""
    @State private var notes = ""
    @State private var iconName = "checklist"
    @State private var userManuallyPickedIcon = false
    @State private var colorToken = AppPreferences.shared.defaultColorToken
    @State private var customColor: Color = TaskPaletteColor.coral.baseColor

    @State private var scheduleMode: TaskScheduleMode = .timeline
    @State private var selectedDate: Date = Date()
    @State private var startTime: Date = Date()
    @State private var durationMinutes: Double = 15

    @State private var subtaskDrafts: [(id: UUID, title: String, isCompleted: Bool)] = []
    @State private var newSubtaskTitle = ""

    @State private var alertAtStart = true
    @State private var alertAtEnd = true
    @State private var alert5MinBefore = false
    @State private var alert15MinBefore = false

    @State private var recurrence: RecurrenceFrequency = .none
    @State private var energyImpact: EnergyImpact = .neutral

    @State private var showIconPicker = false
    @State private var showPresetEditor = false
    @State private var hasLoaded = false

    private var preferences: AppPreferences { .shared }

    private var editingTask: PlannerTask? {
        guard let id = presentation.taskID else { return nil }
        return allTasks.first { $0.id == id }
    }

    var body: some View {
        let style = TaskColorStyle(token: colorToken)

        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    heroTitleCard(accent: style.badgeColor)
                    scheduleCard(accent: style.badgeColor)
                    colorCard(accent: style.badgeColor)
                    subtasksCard(accent: style.badgeColor)
                    notesCard(accent: style.badgeColor)
                    alertsAndEnergyCard(accent: style.badgeColor)
                }
                .padding(18)
                .padding(.bottom, 24)
            }
            .background(StructTheme.paperCanvas.ignoresSafeArea())
            .navigationTitle(editingTask == nil ? "New Task" : "Edit Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(StructTheme.inkSecondary)
                }

                ToolbarItemGroup(placement: .confirmationAction) {
                    if let existing = editingTask {
                        Menu {
                            Button {
                                duplicateTask(existing)
                            } label: {
                                Label("Duplicate", systemImage: "doc.on.doc")
                            }

                            if existing.isExternal {
                                Button(role: .destructive) {
                                    existing.isHiddenLocally = true
                                    try? modelContext.save()
                                    dismiss()
                                } label: {
                                    Label("Hide from Timeline", systemImage: "eye.slash")
                                }
                            } else {
                                Button(role: .destructive) {
                                    modelContext.delete(existing)
                                    try? modelContext.save()
                                    dismiss()
                                } label: {
                                    Label("Delete Task", systemImage: "trash")
                                }
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .foregroundStyle(StructTheme.inkSecondary)
                        }
                    }

                    Button(editingTask == nil ? "Create" : "Update") {
                        saveAndDismiss()
                    }
                    .fontWeight(.bold)
                    .foregroundStyle(style.badgeColor)
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .sheet(isPresented: $showIconPicker) {
                IconPickerSheet(
                    selectedSymbol: Binding(
                        get: { iconName },
                        set: { newIcon in
                            iconName = newIcon
                            userManuallyPickedIcon = true
                        }
                    ),
                    accentColor: style.badgeColor
                )
            }
            .alert("Duration Presets", isPresented: $showPresetEditor) {
                Button("Standard (15, 30, 45, 60, 90, 120)") {
                    preferences.durationPresets = [15, 30, 45, 60, 90, 120]
                }
                Button("Pomodoro (10, 25, 50, 75, 100)") {
                    preferences.durationPresets = [10, 25, 50, 75, 100]
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Choose quick duration chips shown inside the task editor.")
            }
            .onAppear {
                loadInitialValuesIfNeeded()
            }
            .onChange(of: title) { _, newValue in
                if !userManuallyPickedIcon && editingTask == nil {
                    iconName = IconSuggestionEngine.suggestSymbol(for: newValue)
                }
            }
        }
    }

    private func heroTitleCard(accent: Color) -> some View {
        HStack(spacing: 14) {
            Button {
                AudioHapticEngine.shared.playSelectionTick()
                showIconPicker = true
            } label: {
                ZStack {
                    Circle()
                        .fill(accent)
                        .frame(width: 52, height: 52)
                    Image(systemName: iconName)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.white)
                        .contentTransition(.symbolEffect(.replace))
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Choose task icon")

            VStack(alignment: .leading, spacing: 4) {
                TextField("Task name", text: $title)
                    .structText(.title3, weight: .semibold)
                    .foregroundStyle(StructTheme.inkPrimary)
                    .submitLabel(.done)

                Text(userManuallyPickedIcon ? "Tap icon to change" : "Auto-suggested icon · tap to browse")
                    .structText(.caption2)
                    .foregroundStyle(StructTheme.inkSecondary)
            }
        }
        .padding(16)
        .background(StructTheme.elevatedSurface, in: .rect(cornerRadius: 20, style: .continuous))
    }

    private func scheduleCard(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("Schedule", selection: $scheduleMode) {
                ForEach(TaskScheduleMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            if scheduleMode != .inbox {
                DatePicker("Date", selection: $selectedDate, displayedComponents: .date)
                    .structText(.subheadline, weight: .medium)
            }

            if scheduleMode == .timeline {
                DatePicker("Starts", selection: $startTime, displayedComponents: .hourAndMinute)
                    .structText(.subheadline, weight: .medium)

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Duration")
                            .structText(.subheadline, weight: .medium)
                            .foregroundStyle(StructTheme.inkPrimary)
                        Spacer()
                        Text(DayKeyFormatter.formatDuration(minutes: Int(durationMinutes)))
                            .structText(.subheadline, weight: .bold, monospacedDigits: true)
                            .foregroundStyle(accent)

                        Button {
                            showPresetEditor = true
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .foregroundStyle(StructTheme.inkSecondary)
                        }
                        .accessibilityLabel("Customize duration presets")
                    }

                    Slider(value: $durationMinutes, in: 5...240, step: 5)
                        .tint(accent)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(preferences.durationPresets, id: \.self) { preset in
                                let selected = Int(durationMinutes) == preset
                                Button {
                                    AudioHapticEngine.shared.playSelectionTick()
                                    durationMinutes = Double(preset)
                                } label: {
                                    Text(DayKeyFormatter.formatDuration(minutes: preset))
                                        .structText(.caption, weight: .semibold, monospacedDigits: true)
                                        .foregroundStyle(selected ? .white : StructTheme.inkPrimary)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(selected ? accent : StructTheme.secondarySurface, in: .capsule)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(StructTheme.elevatedSurface, in: .rect(cornerRadius: 20, style: .continuous))
    }

    private func colorCard(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Color")
                    .structText(.subheadline, weight: .semibold)
                    .foregroundStyle(StructTheme.inkPrimary)
                Spacer()
                ColorPicker("", selection: $customColor, supportsOpacity: false)
                    .labelsHidden()
                    .onChange(of: customColor) { _, newColor in
                        let hex = newColor.toHexString()
                        colorToken = hex
                    }
                Button("Save Preset") {
                    let hex = customColor.toHexString()
                    var current = preferences.savedCustomHexColors
                    if !current.contains(hex) {
                        current.insert(hex, at: 0)
                        preferences.savedCustomHexColors = current
                    }
                    AudioHapticEngine.shared.playSelectionTick()
                }
                .structText(.caption, weight: .semibold)
                .foregroundStyle(accent)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(TaskPaletteColor.allCases) { palette in
                        colorSwatchButton(token: palette.rawValue, color: palette.baseColor)
                    }
                    ForEach(preferences.savedCustomHexColors, id: \.self) { hex in
                        colorSwatchButton(token: hex, color: Color(hex: hex))
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(16)
        .background(StructTheme.elevatedSurface, in: .rect(cornerRadius: 20, style: .continuous))
    }

    private func colorSwatchButton(token: String, color: Color) -> some View {
        let selected = colorToken.caseInsensitiveCompare(token) == .orderedSame
        return Button {
            AudioHapticEngine.shared.playSelectionTick()
            colorToken = token
            customColor = color
        } label: {
            Circle()
                .fill(color)
                .frame(width: 34, height: 34)
                .overlay {
                    if selected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
        }
        .buttonStyle(.plain)
    }

    private func subtasksCard(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Subtasks")
                .structText(.subheadline, weight: .semibold)
                .foregroundStyle(StructTheme.inkPrimary)

            ForEach(Array(subtaskDrafts.enumerated()), id: \.element.id) { index, item in
                HStack(spacing: 10) {
                    Button {
                        subtaskDrafts[index].isCompleted.toggle()
                        AudioHapticEngine.shared.playSubtaskToggleFeedback()
                    } label: {
                        Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(item.isCompleted ? accent : StructTheme.inkTertiary)
                    }
                    .buttonStyle(.plain)

                    TextField("Subtask", text: Binding(
                        get: { subtaskDrafts[index].title },
                        set: { subtaskDrafts[index].title = $0 }
                    ))
                    .structText(.subheadline)
                    .foregroundStyle(StructTheme.inkPrimary)

                    Button {
                        subtaskDrafts.remove(at: index)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(StructTheme.inkTertiary)
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 8) {
                TextField("Add a step...", text: $newSubtaskTitle)
                    .structText(.subheadline)
                    .onSubmit { appendNewSubtask() }

                Button {
                    appendNewSubtask()
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(accent)
                }
                .disabled(newSubtaskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.top, 4)
        }
        .padding(16)
        .background(StructTheme.elevatedSurface, in: .rect(cornerRadius: 20, style: .continuous))
    }

    private func notesCard(accent: Color) -> some View {
        let detectedLinks = extractURLs(from: notes)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Notes & Links")
                .structText(.subheadline, weight: .semibold)
                .foregroundStyle(StructTheme.inkPrimary)

            TextEditor(text: $notes)
                .frame(minHeight: 74)
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(StructTheme.secondarySurface.opacity(0.6), in: .rect(cornerRadius: 12, style: .continuous))

            if !detectedLinks.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(detectedLinks, id: \.self) { url in
                            Link(destination: url) {
                                Label(url.host ?? url.absoluteString, systemImage: "link")
                                    .structText(.caption, weight: .medium)
                                    .foregroundStyle(accent)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(accent.opacity(0.14), in: .capsule)
                            }
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(StructTheme.elevatedSurface, in: .rect(cornerRadius: 20, style: .continuous))
    }

    private func alertsAndEnergyCard(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if scheduleMode == .timeline {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Alerts")
                        .structText(.subheadline, weight: .semibold)
                    Toggle("At Start", isOn: $alertAtStart).tint(accent)
                    Toggle("At End (Time's Up)", isOn: $alertAtEnd).tint(accent)
                    Toggle("5 minutes before", isOn: $alert5MinBefore).tint(accent)
                    Toggle("15 minutes before", isOn: $alert15MinBefore).tint(accent)
                }

                Divider()
            }

            if scheduleMode != .inbox {
                Picker("Repeat", selection: $recurrence) {
                    ForEach(RecurrenceFrequency.allCases) { freq in
                        Text(freq.displayName).tag(freq)
                    }
                }
            }

            if preferences.energyMonitorEnabled {
                Divider()
                VStack(alignment: .leading, spacing: 8) {
                    Text("Energy Monitor Impact")
                        .structText(.subheadline, weight: .semibold)

                    if scheduleMode != .timeline {
                        Text("Energy Points apply only to timed daily tasks.")
                            .structText(.caption)
                            .foregroundStyle(StructTheme.inkSecondary)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(EnergyImpact.allCases) { impact in
                                    let active = energyImpact == impact
                                    Button {
                                        AudioHapticEngine.shared.playSelectionTick()
                                        energyImpact = impact
                                    } label: {
                                        VStack(spacing: 2) {
                                            Text(impact.displayName)
                                                .structText(.caption, weight: .semibold)
                                            Text(impact.shortLabel)
                                                .structText(.caption2, monospacedDigits: true)
                                        }
                                        .foregroundStyle(active ? .white : StructTheme.inkPrimary)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(active ? accent : StructTheme.secondarySurface, in: .rect(cornerRadius: 12, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(StructTheme.elevatedSurface, in: .rect(cornerRadius: 20, style: .continuous))
    }

    private func loadInitialValuesIfNeeded() {
        guard !hasLoaded else { return }
        hasLoaded = true

        if let existing = editingTask {
            title = existing.title
            notes = existing.notes
            iconName = existing.iconName
            userManuallyPickedIcon = true
            colorToken = existing.colorToken
            customColor = TaskColorStyle(token: existing.colorToken).badgeColor

            if existing.isInbox {
                scheduleMode = .inbox
            } else if existing.isAllDay {
                scheduleMode = .allDay
                selectedDate = DayKeyFormatter.date(from: existing.dayKey ?? "") ?? Date()
            } else {
                scheduleMode = .timeline
                selectedDate = DayKeyFormatter.date(from: existing.dayKey ?? "") ?? Date()
                startTime = Self.dateForMinute(existing.startMinuteOfDay ?? 540)
            }

            durationMinutes = Double(existing.durationMinutes)
            subtaskDrafts = existing.sortedSubtasks.map { ($0.id, $0.title, $0.isCompleted) }
            alertAtStart = existing.alertOffsets.contains(0)
            alertAtEnd = existing.alertAtEnd
            alert5MinBefore = existing.alertOffsets.contains(-5)
            alert15MinBefore = existing.alertOffsets.contains(-15)
            recurrence = existing.recurrence
            energyImpact = existing.energyImpact
        } else {
            if presentation.prefilledInbox {
                scheduleMode = .inbox
            } else if presentation.prefilledAllDay {
                scheduleMode = .allDay
                selectedDate = DayKeyFormatter.date(from: presentation.prefilledDayKey ?? "") ?? Date()
            } else {
                scheduleMode = .timeline
                selectedDate = DayKeyFormatter.date(from: presentation.prefilledDayKey ?? "") ?? Date()
                let startMin = presentation.prefilledStartMinute ?? TimelineLayoutEngine.snap(minute: DayKeyFormatter.minuteOfDay(from: Date()))
                startTime = Self.dateForMinute(startMin)
                durationMinutes = Double(max(5, presentation.prefilledDuration))
            }
        }
    }

    private func appendNewSubtask() {
        let trimmed = newSubtaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        subtaskDrafts.append((UUID(), trimmed, false))
        newSubtaskTitle = ""
        AudioHapticEngine.shared.playSelectionTick()
    }

    private func saveAndDismiss() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return }

        var offsets: [Int] = []
        if alertAtStart { offsets.append(0) }
        if alert5MinBefore { offsets.append(-5) }
        if alert15MinBefore { offsets.append(-15) }

        let targetDayKey: String? = scheduleMode == .inbox ? nil : DayKeyFormatter.string(from: selectedDate)
        let targetStartMinute: Int? = scheduleMode == .timeline ? DayKeyFormatter.minuteOfDay(from: startTime) : nil
        let targetAllDay = scheduleMode == .allDay

        let task = editingTask ?? PlannerTask(title: trimmedTitle)
        task.title = trimmedTitle
        task.notes = notes
        task.iconName = iconName
        task.colorToken = colorToken
        task.dayKey = targetDayKey
        task.startMinuteOfDay = targetStartMinute
        task.isAllDay = targetAllDay
        task.durationMinutes = Int(durationMinutes)
        task.recurrence = scheduleMode == .inbox ? .none : recurrence
        task.energyImpact = scheduleMode == .timeline ? energyImpact : .neutral
        task.alertOffsets = offsets
        task.alertAtEnd = scheduleMode == .timeline ? alertAtEnd : false

        // Sync subtasks cleanly
        for existingSub in task.subtasks {
            modelContext.delete(existingSub)
        }
        task.subtasks = []
        for (idx, draft) in subtaskDrafts.enumerated() where !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let sub = TaskSubtask(id: draft.id, title: draft.title, isCompleted: draft.isCompleted, sortOrder: idx)
            task.subtasks.append(sub)
        }

        if editingTask == nil {
            modelContext.insert(task)
        }
        try? modelContext.save()
        AudioHapticEngine.shared.playCompletionFeedback()
        dismiss()
    }

    private func duplicateTask(_ source: PlannerTask) {
        let copy = PlannerTask(
            title: "\(source.title) Copy",
            notes: source.notes,
            iconName: source.iconName,
            colorToken: source.colorToken,
            dayKey: source.dayKey,
            startMinuteOfDay: source.startMinuteOfDay.map { min(1425, $0 + source.durationMinutes) },
            durationMinutes: source.durationMinutes,
            isAllDay: source.isAllDay,
            recurrence: .none,
            energyImpact: source.energyImpact,
            alertOffsets: source.alertOffsets,
            alertAtEnd: source.alertAtEnd
        )
        for sub in source.sortedSubtasks {
            copy.subtasks.append(TaskSubtask(title: sub.title, isCompleted: false, sortOrder: sub.sortOrder))
        }
        modelContext.insert(copy)
        try? modelContext.save()
        AudioHapticEngine.shared.playCompletionFeedback()
        dismiss()
    }

    private func extractURLs(from text: String) -> [URL] {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return detector.matches(in: text, options: [], range: range).compactMap(\.url)
    }

    private static func dateForMinute(_ minute: Int) -> Date {
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = minute / 60
        comps.minute = minute % 60
        return Calendar.current.date(from: comps) ?? Date()
    }
}
