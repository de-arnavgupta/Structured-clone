import SwiftUI

struct WeekHeaderStripView: View {
    @Binding var selectedDate: Date
    @Binding var perspective: TimelinePerspective
    let allTasks: [PlannerTask]
    let dragCoordinator: SpatialDragCoordinator
    @Binding var copiedDaySourceKey: String?
    let onOpenReplan: () -> Void
    let onOpenEnergy: () -> Void
    let onPasteDay: (Date, Bool) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var weekNamespace

    @State private var weekOffset: Int = 0
    private var preferences: AppPreferences { .shared }
    private var calendar: Calendar { .current }

    var body: some View {
        let dayBlocks = TimelineLayoutEngine.dayBlocks(from: allTasks, on: selectedDate, calendar: calendar)
        let energySummary = TimelineLayoutEngine.computeEnergySummary(
            forTimedBlocks: dayBlocks,
            dailyLimit: preferences.dailyEnergyLimit
        )
        let pastIncompleteCount = TimelineLayoutEngine.pastIncompleteTasks(from: allTasks).count

        VStack(spacing: 10) {
            // Top Header Row
            HStack(spacing: 10) {
                Menu {
                    ForEach(TimelinePerspective.allCases) { mode in
                        Button {
                            AudioHapticEngine.shared.playSelectionTick()
                            StructMotion.run(StructMotion.gentle, reduceMotion: reduceMotion) {
                                perspective = mode
                            }
                        } label: {
                            Label(mode.displayName, systemImage: mode == perspective ? "checkmark" : iconForPerspective(mode))
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(selectedDate.formatted(.dateTime.month(.wide).year()))
                            .structText(.title3, weight: .bold)
                            .foregroundStyle(StructTheme.inkPrimary)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(StructTheme.inkSecondary)
                    }
                }
                .accessibilityLabel("Change calendar view, currently \(perspective.displayName)")

                if !calendar.isDateInToday(selectedDate) {
                    Button {
                        AudioHapticEngine.shared.playSelectionTick()
                        StructMotion.run(StructMotion.snappy, reduceMotion: reduceMotion) {
                            weekOffset = 0
                            selectedDate = calendar.startOfDay(for: Date())
                        }
                    } label: {
                        Text("Today")
                            .structText(.caption, weight: .bold)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(TaskColorStyle(token: preferences.defaultColorToken).badgeColor, in: .capsule)
                    }
                    .transition(.scale.combined(with: .opacity))
                }

                Spacer()

                if pastIncompleteCount > 0 {
                    Button {
                        AudioHapticEngine.shared.playSelectionTick()
                        onOpenReplan()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.uturn.forward.circle.fill")
                                .font(.system(size: 13))
                            Text("\(pastIncompleteCount)")
                                .structText(.caption, weight: .bold, monospacedDigits: true)
                        }
                        .foregroundStyle(StructTheme.liveIndicator)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(StructTheme.liveIndicator.opacity(0.14), in: .capsule)
                    }
                    .accessibilityLabel("Replan \(pastIncompleteCount) unfinished tasks")
                }

                if preferences.energyMonitorEnabled {
                    Button {
                        AudioHapticEngine.shared.playSelectionTick()
                        onOpenEnergy()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: energySummary.isOverloaded ? "bolt.trianglebadge.exclamationmark.fill" : "bolt.fill")
                                .font(.system(size: 12, weight: .semibold))
                            Text("\(energySummary.netUsedPoints)/\(energySummary.dailyLimit)")
                                .structText(.caption, weight: .semibold, monospacedDigits: true)
                        }
                        .foregroundStyle(energySummary.isOverloaded ? StructTheme.destructiveRed : StructTheme.inkPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            energySummary.isOverloaded
                                ? StructTheme.destructiveRed.opacity(0.15)
                                : StructTheme.secondarySurface,
                            in: .capsule
                        )
                    }
                    .accessibilityLabel("Energy Monitor: \(energySummary.netUsedPoints) of \(energySummary.dailyLimit)")
                }

                Menu {
                    Section("Timeline Density") {
                        ForEach(TimelineDensityMode.allCases) { mode in
                            Button {
                                AudioHapticEngine.shared.playSelectionTick()
                                StructMotion.run(StructMotion.gentle, reduceMotion: reduceMotion) {
                                    preferences.densityMode = mode
                                }
                            } label: {
                                Label(
                                    mode.displayName,
                                    systemImage: preferences.densityMode == mode ? "checkmark.circle.fill" : "circle"
                                )
                            }
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(StructTheme.inkSecondary)
                        .frame(width: 32, height: 32)
                }
                .accessibilityLabel("Timeline layout options")
            }
            .padding(.horizontal, 18)

            // Swipeable 7-Day Week Strip
            if perspective == .daily {
                TabView(selection: $weekOffset) {
                    ForEach(-52...52, id: \.self) { offset in
                        weekRow(forOffset: offset)
                            .tag(offset)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(height: 62)
                .onChange(of: selectedDate) { _, newDate in
                    let todayWeek = weekStart(for: Date())
                    let targetWeek = weekStart(for: newDate)
                    let diff = calendar.dateComponents([.weekOfYear], from: todayWeek, to: targetWeek).weekOfYear ?? 0
                    if diff != weekOffset {
                        weekOffset = diff
                    }
                }
            }
        }
        .padding(.top, 8)
        .padding(.bottom, 6)
        .background(StructTheme.paperCanvas)
    }

    private func weekRow(forOffset offset: Int) -> some View {
        let baseWeekStart = calendar.date(byAdding: .weekOfYear, value: offset, to: weekStart(for: Date())) ?? Date()
        let days = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: baseWeekStart) }
        let accent = TaskColorStyle(token: preferences.defaultColorToken).badgeColor

        return HStack(spacing: 4) {
            ForEach(days, id: \.self) { day in
                let dayKey = DayKeyFormatter.string(from: day, calendar: calendar)
                let isSelected = calendar.isDate(day, inSameDayAs: selectedDate)
                let isToday = calendar.isDateInToday(day)
                let isHoveredForDrop = dragCoordinator.hoveredDayKey == dayKey
                let dotColors = dayDotColors(for: day)

                Button {
                    AudioHapticEngine.shared.playSelectionTick()
                    StructMotion.run(StructMotion.snappy, reduceMotion: reduceMotion) {
                        selectedDate = day
                    }
                } label: {
                    VStack(spacing: 4) {
                        Text(day.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                            .font(.system(size: 10, weight: .bold, design: preferences.fontStyle == .rounded ? .rounded : .default))
                            .foregroundStyle(isSelected ? .white.opacity(0.9) : (isToday ? accent : StructTheme.inkSecondary))

                        Text(day.formatted(.dateTime.day()))
                            .structText(.subheadline, weight: isSelected || isToday ? .bold : .medium, monospacedDigits: true)
                            .foregroundStyle(isSelected ? .white : (isToday ? accent : StructTheme.inkPrimary))

                        HStack(spacing: 2.5) {
                            if dotColors.isEmpty {
                                Circle().fill(Color.clear).frame(width: 4, height: 4)
                            } else {
                                ForEach(Array(dotColors.prefix(3).enumerated()), id: \.offset) { _, color in
                                    Circle()
                                        .fill(isSelected ? Color.white.opacity(0.85) : color)
                                        .frame(width: 4, height: 4)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(accent)
                                .matchedGeometryEffect(id: "selectedDayPill", in: weekNamespace)
                        } else if isHoveredForDrop {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(accent.opacity(0.22))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(accent, lineWidth: 1.5)
                                )
                        }
                    }
                }
                .buttonStyle(.plain)
                .background {
                    Color.clear.onGeometryChange(for: CGRect.self) { proxy in
                        proxy.frame(in: .named("plannerRoot"))
                    } action: { newFrame in
                        dragCoordinator.dayChipFrames[dayKey] = newFrame
                    }
                }
                .contextMenu {
                    Button {
                        onOpenReplan()
                    } label: {
                        Label("Replan Past Tasks", systemImage: "arrow.uturn.forward.circle")
                    }

                    Button {
                        copiedDaySourceKey = dayKey
                        AudioHapticEngine.shared.playSelectionTick()
                    } label: {
                        Label("Copy Tasks From Day", systemImage: "doc.on.doc")
                    }

                    if copiedDaySourceKey != nil {
                        Button {
                            onPasteDay(day, false)
                        } label: {
                            Label("Paste Regular Tasks Here", systemImage: "doc.on.clipboard")
                        }
                        Button {
                            onPasteDay(day, true)
                        } label: {
                            Label("Paste All (Include Recurring)", systemImage: "doc.on.clipboard.fill")
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 14)
    }

    private func weekStart(for date: Date) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    private func dayDotColors(for date: Date) -> [Color] {
        let matches = allTasks.filter { !$0.isBookendAnchor && $0.occurs(on: date, calendar: calendar) }
        var seen: [String] = []
        for task in matches where !seen.contains(task.colorToken) {
            seen.append(task.colorToken)
        }
        return seen.map { TaskColorStyle(token: $0).badgeColor }
    }

    private func iconForPerspective(_ mode: TimelinePerspective) -> String {
        switch mode {
        case .daily: "calendar.day.timeline.left"
        case .weekly: "calendar"
        case .monthly: "calendar.circle"
        }
    }
}
