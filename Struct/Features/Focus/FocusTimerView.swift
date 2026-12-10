import SwiftData
import SwiftUI
import TipKit
import UIKit

enum FocusIntervalPreset: String, CaseIterable, Identifiable {
    case block = "Full Block"
    case pomodoro = "Pomodoro (25/5)"
    case deepWork = "Deep Focus (50/10)"

    var id: String { rawValue }
}

struct FocusTimerView: View {
    let task: PlannerTask
    let dayKey: String

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var preset: FocusIntervalPreset = .block
    @State private var totalSeconds: Int = 900
    @State private var remainingSeconds: Int = 900
    @State private var isRunning = true
    @State private var isBreakPhase = false
    @State private var showSeconds = true
    @State private var keepScreenAwake = true
    @State private var lastTickDate = Date()

    private var secondsTip: TapSecondsHideTip { TapSecondsHideTip() }

    var body: some View {
        let style = TaskColorStyle(token: task.colorToken)
        let activeColor = isBreakPhase ? TaskPaletteColor.sage.baseColor : style.badgeColor
        let progress = totalSeconds > 0 ? 1.0 - (Double(remainingSeconds) / Double(totalSeconds)) : 1.0

        ZStack {
            LinearGradient(
                colors: [
                    StructTheme.paperCanvas,
                    activeColor.opacity(colorScheme == .dark ? 0.18 : 0.12)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 20) {
                // Top Bar
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(StructTheme.inkPrimary)
                            .frame(width: 38, height: 38)
                            .background(StructTheme.elevatedSurface, in: .circle)
                    }
                    .accessibilityLabel("Exit Focus Mode")

                    Spacer()

                    Picker("Interval", selection: $preset) {
                        ForEach(FocusIntervalPreset.allCases) { p in
                            Text(p.rawValue).tag(p)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(activeColor)
                    .onChange(of: preset) { _, newPreset in
                        configurePreset(newPreset)
                    }

                    Spacer()

                    Button {
                        keepScreenAwake.toggle()
                        UIApplication.shared.isIdleTimerDisabled = keepScreenAwake
                        AudioHapticEngine.shared.playSelectionTick()
                    } label: {
                        Image(systemName: keepScreenAwake ? "sun.max.fill" : "moon.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(keepScreenAwake ? activeColor : StructTheme.inkSecondary)
                            .frame(width: 38, height: 38)
                            .background(StructTheme.elevatedSurface, in: .circle)
                    }
                    .accessibilityLabel(keepScreenAwake ? "Keeping screen awake" : "Auto-lock allowed")
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)

                // Tap-to-Hide-Seconds Countdown
                Button {
                    secondsTip.invalidate(reason: .actionPerformed)
                    AudioHapticEngine.shared.playSelectionTick()
                    StructMotion.run(StructMotion.snappy, reduceMotion: reduceMotion) {
                        showSeconds.toggle()
                    }
                } label: {
                    VStack(spacing: 4) {
                        Text(isBreakPhase ? "BREAK TIME" : "FOCUSING")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .tracking(1.4)
                            .foregroundStyle(activeColor)

                        Text(formattedCountdown)
                            .font(.system(size: 52, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(StructTheme.inkPrimary)
                            .contentTransition(.numericText())
                    }
                }
                .buttonStyle(.plain)
                .popoverTip(secondsTip, arrowEdge: .top)
                .accessibilityLabel("Remaining time \(formattedCountdown). Tap to toggle seconds.")

                // Circular Progress Ring around Task Icon
                ZStack {
                    Circle()
                        .stroke(activeColor.opacity(0.18), lineWidth: 16)
                        .frame(width: 210, height: 210)

                    Circle()
                        .trim(from: 0, to: CGFloat(max(0, min(1, progress))))
                        .stroke(activeColor, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 210, height: 210)
                        .animation(.linear(duration: 0.5), value: progress)

                    Circle()
                        .fill(activeColor.opacity(0.14))
                        .frame(width: 152, height: 152)

                    Image(systemName: isBreakPhase ? "cup.and.saucer.fill" : task.iconName)
                        .font(.system(size: 46, weight: .semibold))
                        .foregroundStyle(activeColor)
                }

                VStack(spacing: 6) {
                    Text(task.title)
                        .structText(.title2, weight: .bold)
                        .foregroundStyle(StructTheme.inkPrimary)
                        .multilineTextAlignment(.center)
                    if !task.notes.isEmpty {
                        Text(task.notes)
                            .structText(.subheadline)
                            .foregroundStyle(StructTheme.inkSecondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.horizontal, 28)

                // Subtasks directly inside Focus Mode
                if !task.sortedSubtasks.isEmpty {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(task.sortedSubtasks) { sub in
                                Button {
                                    sub.isCompleted.toggle()
                                    try? modelContext.save()
                                    AudioHapticEngine.shared.playSubtaskToggleFeedback()
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: sub.isCompleted ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(sub.isCompleted ? activeColor : StructTheme.inkTertiary)
                                        Text(sub.title)
                                            .structText(.subheadline, weight: .medium)
                                            .foregroundStyle(sub.isCompleted ? StructTheme.inkSecondary : StructTheme.inkPrimary)
                                            .strikethrough(sub.isCompleted)
                                        Spacer()
                                    }
                                    .padding(12)
                                    .background(StructTheme.elevatedSurface, in: .rect(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 24)
                    }
                    .frame(maxHeight: 150)
                }

                Spacer()

                // Transport Controls
                HStack(spacing: 16) {
                    Button {
                        AudioHapticEngine.shared.playSelectionTick()
                        isRunning.toggle()
                        lastTickDate = Date()
                        FocusLiveActivityManager.shared.update(
                            remainingSeconds: remainingSeconds,
                            isPaused: !isRunning,
                            isBreakPhase: isBreakPhase
                        )
                    } label: {
                        Label(isRunning ? "Pause" : "Resume", systemImage: isRunning ? "pause.fill" : "play.fill")
                            .structText(.headline, weight: .semibold)
                            .foregroundStyle(StructTheme.inkPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(StructTheme.elevatedSurface, in: .rect(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        if !task.isCompleted(on: dayKey) {
                            task.toggleCompleted(on: dayKey)
                            try? modelContext.save()
                        }
                        AudioHapticEngine.shared.playCompletionFeedback()
                        dismiss()
                    } label: {
                        Label("Complete", systemImage: "checkmark")
                            .structText(.headline, weight: .semibold)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(activeColor, in: .rect(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 28)
            }
        }
        .onAppear {
            configurePreset(.block)
            UIApplication.shared.isIdleTimerDisabled = keepScreenAwake
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            FocusLiveActivityManager.shared.endAll()
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard isRunning else { continue }
                if remainingSeconds > 0 {
                    remainingSeconds -= 1
                } else {
                    AudioHapticEngine.shared.playFocusBell()
                    if preset != .block {
                        isBreakPhase.toggle()
                        let nextMins = breakOrWorkMinutes(for: preset, isBreak: isBreakPhase)
                        totalSeconds = nextMins * 60
                        remainingSeconds = totalSeconds
                        FocusLiveActivityManager.shared.update(
                            remainingSeconds: remainingSeconds,
                            isPaused: false,
                            isBreakPhase: isBreakPhase
                        )
                    } else {
                        isRunning = false
                        FocusLiveActivityManager.shared.update(
                            remainingSeconds: 0,
                            isPaused: true,
                            isBreakPhase: isBreakPhase
                        )
                    }
                }
            }
        }
    }

    private var formattedCountdown: String {
        if showSeconds {
            let mins = remainingSeconds / 60
            let secs = remainingSeconds % 60
            return String(format: "%02d:%02d", mins, secs)
        } else {
            let mins = max(1, Int(ceil(Double(remainingSeconds) / 60.0)))
            return "\(mins)m left"
        }
    }

    private func configurePreset(_ preset: FocusIntervalPreset) {
        isBreakPhase = false
        let mins = breakOrWorkMinutes(for: preset, isBreak: false)
        totalSeconds = mins * 60
        remainingSeconds = totalSeconds
        isRunning = true
        FocusLiveActivityManager.shared.start(task: task, durationSeconds: totalSeconds, isBreakPhase: false)
    }

    private func breakOrWorkMinutes(for preset: FocusIntervalPreset, isBreak: Bool) -> Int {
        switch preset {
        case .block: max(1, task.durationMinutes)
        case .pomodoro: isBreak ? 5 : 25
        case .deepWork: isBreak ? 10 : 50
        }
    }
}
