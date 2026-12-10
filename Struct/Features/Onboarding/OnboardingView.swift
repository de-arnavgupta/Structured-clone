import SwiftData
import SwiftUI

struct OnboardingView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var stepIndex = 0
    @State private var wakeDate: Date = Self.dateForMinute(AppPreferences.shared.wakeMinuteOfDay)
    @State private var sleepDate: Date = Self.dateForMinute(AppPreferences.shared.sleepMinuteOfDay)
    @State private var selectedAccent: TaskPaletteColor = TaskPaletteColor(rawValue: AppPreferences.shared.defaultColorToken) ?? .coral
    @State private var selectedFontStyle: AppFontStyle = AppPreferences.shared.fontStyle
    @State private var calendarConnected = false
    @State private var notificationsConnected = false

    private var preferences: AppPreferences { .shared }
    private var totalSteps: Int { 5 }

    var body: some View {
        ZStack {
            StructTheme.paperCanvas.ignoresSafeArea()

            VStack(spacing: 0) {
                topProgressBar
                    .padding(.horizontal, 24)
                    .padding(.top, 14)

                TabView(selection: $stepIndex) {
                    welcomeStep.tag(0)
                    bookendsStep.tag(1)
                    calendarStep.tag(2)
                    notificationsStep.tag(3)
                    personalizeStep.tag(4)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(reduceMotion ? .easeInOut(duration: 0.2) : StructMotion.gentle, value: stepIndex)
            }
        }
        .environment(\.appFontStyle, selectedFontStyle)
    }

    private var topProgressBar: some View {
        HStack(spacing: 8) {
            if stepIndex > 0 {
                Button {
                    AudioHapticEngine.shared.playSelectionTick()
                    StructMotion.run(StructMotion.snappy, reduceMotion: reduceMotion) {
                        stepIndex -= 1
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(StructTheme.inkPrimary)
                        .frame(width: 34, height: 34)
                        .background(StructTheme.secondarySurface, in: .circle)
                }
            } else {
                Spacer().frame(width: 34, height: 34)
            }

            HStack(spacing: 6) {
                ForEach(0..<totalSteps, id: \.self) { index in
                    Capsule()
                        .fill(index <= stepIndex ? selectedAccent.baseColor : StructTheme.spineLine)
                        .frame(height: 5)
                        .animation(StructMotion.snappy, value: stepIndex)
                }
            }

            Spacer().frame(width: 34, height: 34)
        }
    }

    private var welcomeStep: some View {
        VStack(spacing: 24) {
            Spacer()

            ZStack {
                Circle()
                    .fill(selectedAccent.baseColor.opacity(0.14))
                    .frame(width: 196, height: 196)
                VStack(spacing: 10) {
                    heroPreviewPill(icon: "sun.max.fill", title: "Morning Walk", color: .butter, time: "08:00")
                        .offset(x: -10)
                    heroPreviewPill(icon: "laptopcomputer", title: "Focused Work", color: .coral, time: "09:30")
                        .offset(x: 12)
                    heroPreviewPill(icon: "moon.stars.fill", title: "Wind Down", color: .lavender, time: "22:30")
                        .offset(x: -6)
                }
            }
            .padding(.bottom, 8)

            VStack(spacing: 12) {
                Text("Your day, visually structured")
                    .structText(.largeTitle, weight: .bold)
                    .foregroundStyle(StructTheme.inkPrimary)
                    .multilineTextAlignment(.center)

                Text("One calm timeline combining your calendar, tasks, and energy—designed so you always know what's next without overwhelm.")
                    .structText(.body)
                    .foregroundStyle(StructTheme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            }

            Spacer()

            primaryActionButton(title: "Let's shape your day") {
                advanceStep()
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 28)
    }

    private var bookendsStep: some View {
        let wakeMinute = DayKeyFormatter.minuteOfDay(from: wakeDate)
        let sleepMinute = max(wakeMinute + 120, DayKeyFormatter.minuteOfDay(from: sleepDate))

        return VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 8) {
                        Text("Frame your day")
                            .structText(.title, weight: .bold)
                            .foregroundStyle(StructTheme.inkPrimary)
                        Text("We'll anchor your timeline with Rise & Shine and Wind Down so you never start from a blank grid.")
                            .structText(.subheadline)
                            .foregroundStyle(StructTheme.inkSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 14)

                    OnboardingMiniTimelinePreview(
                        wakeMinute: wakeMinute,
                        sleepMinute: sleepMinute,
                        accentToken: selectedAccent.rawValue
                    )

                    VStack(spacing: 12) {
                        HStack {
                            Label("Wake up", systemImage: "sun.max.fill")
                                .structText(.body, weight: .semibold)
                                .foregroundStyle(StructTheme.inkPrimary)
                            Spacer()
                            DatePicker("", selection: $wakeDate, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }
                        .padding(14)
                        .background(StructTheme.elevatedSurface, in: .rect(cornerRadius: 16, style: .continuous))

                        HStack {
                            Label("Bedtime", systemImage: "moon.stars.fill")
                                .structText(.body, weight: .semibold)
                                .foregroundStyle(StructTheme.inkPrimary)
                            Spacer()
                            DatePicker("", selection: $sleepDate, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }
                        .padding(14)
                        .background(StructTheme.elevatedSurface, in: .rect(cornerRadius: 16, style: .continuous))
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)

            primaryActionButton(title: "Set Day Anchors") {
                advanceStep()
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
    }

    private var calendarStep: some View {
        VStack(spacing: 24) {
            Spacer()

            ZStack {
                Circle()
                    .fill(TaskPaletteColor.sky.baseColor.opacity(0.16))
                    .frame(width: 124, height: 124)
                Image(systemName: calendarConnected ? "checkmark.circle.fill" : "calendar.badge.clock")
                    .font(.system(size: 52, weight: .medium))
                    .foregroundStyle(TaskPaletteColor.sky.baseColor)
                    .contentTransition(.symbolEffect(.replace))
            }

            VStack(spacing: 10) {
                Text("Bring your calendars along")
                    .structText(.title, weight: .bold)
                    .foregroundStyle(StructTheme.inkPrimary)
                    .multilineTextAlignment(.center)

                Text("Struct reads your Apple Calendar events and Reminders one-way so meetings sit side-by-side with tasks—without modifying your external calendars.")
                    .structText(.body)
                    .foregroundStyle(StructTheme.inkSecondary)
                    .multilineTextAlignment(.center)
            }

            Spacer()

            VStack(spacing: 12) {
                primaryActionButton(title: calendarConnected ? "Connected — Continue" : "Sync Calendar & Reminders") {
                    if calendarConnected {
                        advanceStep()
                    } else {
                        Task {
                            let calOK = await EventKitImporter.shared.requestCalendarAccess()
                            let remOK = await EventKitImporter.shared.requestRemindersAccess()
                            preferences.importCalendarsEnabled = calOK
                            preferences.importRemindersEnabled = remOK
                            calendarConnected = calOK || remOK
                            if calendarConnected {
                                AudioHapticEngine.shared.playCompletionFeedback()
                            }
                            advanceStep()
                        }
                    }
                }

                Button("Skip for now") {
                    advanceStep()
                }
                .structText(.subheadline, weight: .medium)
                .foregroundStyle(StructTheme.inkSecondary)
                .padding(.vertical, 6)
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 28)
    }

    private var notificationsStep: some View {
        VStack(spacing: 24) {
            Spacer()

            ZStack {
                Circle()
                    .fill(TaskPaletteColor.peach.baseColor.opacity(0.18))
                    .frame(width: 124, height: 124)
                Image(systemName: notificationsConnected ? "bell.badge.fill" : "bell.and.waves.left.and.right.fill")
                    .font(.system(size: 50, weight: .medium))
                    .foregroundStyle(TaskPaletteColor.peach.baseColor)
                    .contentTransition(.symbolEffect(.replace))
            }

            VStack(spacing: 10) {
                Text("Gentle start & end nudges")
                    .structText(.title, weight: .bold)
                    .foregroundStyle(StructTheme.inkPrimary)
                    .multilineTextAlignment(.center)

                Text("Get calm reminders when a block begins and finishes, plus a gentle Replan check-in only if more than three tasks slip past.")
                    .structText(.body)
                    .foregroundStyle(StructTheme.inkSecondary)
                    .multilineTextAlignment(.center)
            }

            Spacer()

            VStack(spacing: 12) {
                primaryActionButton(title: notificationsConnected ? "Notifications Ready" : "Enable Gentle Nudges") {
                    if notificationsConnected {
                        advanceStep()
                    } else {
                        Task {
                            let granted = await NotificationScheduler.shared.requestAuthorization()
                            notificationsConnected = granted
                            if granted {
                                AudioHapticEngine.shared.playCompletionFeedback()
                            }
                            advanceStep()
                        }
                    }
                }

                Button("Maybe later") {
                    advanceStep()
                }
                .structText(.subheadline, weight: .medium)
                .foregroundStyle(StructTheme.inkSecondary)
                .padding(.vertical, 6)
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 28)
    }

    private var personalizeStep: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 8) {
                        Text("Make it feel calm")
                            .structText(.title, weight: .bold)
                            .foregroundStyle(StructTheme.inkPrimary)
                        Text("Pick your signature accent palette and reading style. You can change these anytime in Settings.")
                            .structText(.subheadline)
                            .foregroundStyle(StructTheme.inkSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 14)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Accent Palette")
                            .structText(.caption, weight: .semibold)
                            .foregroundStyle(StructTheme.inkSecondary)

                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                            ForEach(TaskPaletteColor.allCases) { palette in
                                Button {
                                    AudioHapticEngine.shared.playSelectionTick()
                                    StructMotion.run(StructMotion.snappy, reduceMotion: reduceMotion) {
                                        selectedAccent = palette
                                    }
                                } label: {
                                    VStack(spacing: 6) {
                                        Circle()
                                            .fill(palette.baseColor)
                                            .frame(width: 40, height: 40)
                                            .overlay {
                                                if selectedAccent == palette {
                                                    Image(systemName: "checkmark")
                                                        .font(.system(size: 14, weight: .bold))
                                                        .foregroundStyle(.white)
                                                }
                                            }
                                        Text(palette.displayName.components(separatedBy: " ").first ?? "")
                                            .structText(.caption2, weight: .medium)
                                            .foregroundStyle(StructTheme.inkSecondary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(16)
                        .background(StructTheme.elevatedSurface, in: .rect(cornerRadius: 20, style: .continuous))
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Typography")
                            .structText(.caption, weight: .semibold)
                            .foregroundStyle(StructTheme.inkSecondary)

                        ForEach(AppFontStyle.allCases) { style in
                            Button {
                                AudioHapticEngine.shared.playSelectionTick()
                                selectedFontStyle = style
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(style.displayName)
                                            .structText(.subheadline, weight: .semibold)
                                            .foregroundStyle(StructTheme.inkPrimary)
                                        Text(style.subtitle)
                                            .structText(.caption)
                                            .foregroundStyle(StructTheme.inkSecondary)
                                    }
                                    Spacer()
                                    Image(systemName: selectedFontStyle == style ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(selectedFontStyle == style ? selectedAccent.baseColor : StructTheme.inkTertiary)
                                        .font(.system(size: 20))
                                }
                                .padding(14)
                                .background(StructTheme.elevatedSurface, in: .rect(cornerRadius: 16, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)

            primaryActionButton(title: "Start Planning") {
                completeOnboarding()
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
    }

    private func heroPreviewPill(icon: String, title: String, color: TaskPaletteColor, time: String) -> some View {
        HStack(spacing: 10) {
            Circle()
                .fill(color.baseColor)
                .frame(width: 28, height: 28)
                .overlay {
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                }
            Text(title)
                .structText(.subheadline, weight: .semibold)
                .foregroundStyle(StructTheme.inkPrimary)
            Spacer(minLength: 10)
            Text(time)
                .structText(.caption, weight: .medium, monospacedDigits: true)
                .foregroundStyle(StructTheme.inkSecondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(width: 235)
        .background(StructTheme.elevatedSurface, in: .rect(cornerRadius: 16, style: .continuous))
        .shadow(color: Color.black.opacity(0.06), radius: 10, y: 4)
    }

    private func primaryActionButton(title: String, action: @escaping () -> Void) -> some View {
        Button {
            AudioHapticEngine.shared.playSelectionTick()
            action()
        } label: {
            Text(title)
                .structText(.headline, weight: .semibold)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(selectedAccent.baseColor, in: .rect(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func advanceStep() {
        StructMotion.run(StructMotion.snappy, reduceMotion: reduceMotion) {
            stepIndex = min(totalSteps - 1, stepIndex + 1)
        }
    }

    private func completeOnboarding() {
        let wakeMinute = DayKeyFormatter.minuteOfDay(from: wakeDate)
        let sleepMinute = max(wakeMinute + 120, DayKeyFormatter.minuteOfDay(from: sleepDate))

        preferences.wakeMinuteOfDay = wakeMinute
        preferences.sleepMinuteOfDay = sleepMinute
        preferences.defaultColorToken = selectedAccent.rawValue
        preferences.fontStyle = selectedFontStyle

        let todayKey = DayKeyFormatter.string(from: Date())
        let existing = (try? modelContext.fetch(FetchDescriptor<PlannerTask>())) ?? []
        if existing.filter(\.isBookendAnchor).isEmpty {
            let rise = PlannerTask(
                title: "Rise & Shine",
                notes: "Start your morning gently.",
                iconName: "sun.max.fill",
                colorToken: TaskPaletteColor.butter.rawValue,
                dayKey: todayKey,
                startMinuteOfDay: wakeMinute,
                durationMinutes: 30,
                isBookendAnchor: true,
                recurrence: .daily,
                energyImpact: .rechargingLow,
                alertOffsets: [0],
                alertAtEnd: false
            )
            let windDown = PlannerTask(
                title: "Wind Down",
                notes: "Step away from screens and prepare for rest.",
                iconName: "moon.stars.fill",
                colorToken: TaskPaletteColor.lavender.rawValue,
                dayKey: todayKey,
                startMinuteOfDay: sleepMinute,
                durationMinutes: 30,
                isBookendAnchor: true,
                recurrence: .daily,
                energyImpact: .rechargingHigh,
                alertOffsets: [0],
                alertAtEnd: false
            )
            modelContext.insert(rise)
            modelContext.insert(windDown)
            try? modelContext.save()
        }

        AudioHapticEngine.shared.playCompletionFeedback()
        StructMotion.run(StructMotion.gentle, reduceMotion: reduceMotion) {
            preferences.hasCompletedOnboarding = true
        }
    }

    private static func dateForMinute(_ minute: Int) -> Date {
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = minute / 60
        comps.minute = minute % 60
        return Calendar.current.date(from: comps) ?? Date()
    }
}
