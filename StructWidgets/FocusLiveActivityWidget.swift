import ActivityKit
import SwiftUI
import WidgetKit

struct FocusLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            let accent = WidgetTheme.badgeColor(for: context.attributes.colorToken)
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    Circle()
                        .fill(accent)
                        .frame(width: 40, height: 40)
                        .overlay {
                            Image(systemName: context.state.isBreakPhase ? "cup.and.saucer.fill" : context.attributes.iconName)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                        }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.state.isBreakPhase ? "BREAK" : "FOCUSING")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(accent)
                        Text(context.attributes.taskTitle)
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(WidgetTheme.inkPrimary)
                            .lineLimit(1)
                    }

                    Spacer()

                    if context.state.isPaused {
                        Text(pausedText(seconds: context.state.pausedRemainingSeconds))
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(WidgetTheme.inkSecondary)
                    } else {
                        Text(timerInterval: context.state.timerInterval, countsDown: true)
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(WidgetTheme.inkPrimary)
                    }
                }

                if !context.state.isPaused {
                    ProgressView(timerInterval: context.state.timerInterval, countsDown: true) {
                        EmptyView()
                    } currentValueLabel: {
                        EmptyView()
                    }
                    .tint(accent)
                }
            }
            .padding(16)
            .activityBackgroundTint(WidgetTheme.paperCanvas)
            .activitySystemActionForegroundColor(accent)
        } dynamicIsland: { context in
            let accent = WidgetTheme.badgeColor(for: context.attributes.colorToken)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Circle()
                        .fill(accent)
                        .frame(width: 34, height: 34)
                        .overlay {
                            Image(systemName: context.state.isBreakPhase ? "cup.and.saucer.fill" : context.attributes.iconName)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.taskTitle)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if context.state.isPaused {
                        Text("Paused")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                    } else {
                        Text(timerInterval: context.state.timerInterval, countsDown: true)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(accent)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if !context.state.isPaused {
                        ProgressView(timerInterval: context.state.timerInterval, countsDown: true) {
                            EmptyView()
                        } currentValueLabel: {
                            EmptyView()
                        }
                        .tint(accent)
                    }
                }
            } compactLeading: {
                Image(systemName: context.state.isBreakPhase ? "cup.and.saucer.fill" : context.attributes.iconName)
                    .foregroundStyle(accent)
            } compactTrailing: {
                if context.state.isPaused {
                    Image(systemName: "pause.fill")
                        .foregroundStyle(.secondary)
                } else {
                    Text(timerInterval: context.state.timerInterval, countsDown: true)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(accent)
                        .frame(maxWidth: 46)
                }
            } minimal: {
                Image(systemName: context.attributes.iconName)
                    .foregroundStyle(accent)
            }
        }
    }

    private func pausedText(seconds: Int) -> String {
        String(format: "%02d:%02d", max(0, seconds) / 60, max(0, seconds) % 60)
    }
}
