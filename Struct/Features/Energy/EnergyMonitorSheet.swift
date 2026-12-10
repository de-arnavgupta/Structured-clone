import SwiftData
import SwiftUI

struct EnergyMonitorSheet: View {
    let date: Date

    @Environment(\.dismiss) private var dismiss
    @Query private var allTasks: [PlannerTask]
    @State private var preferences = AppPreferences.shared

    var body: some View {
        let blocks = TimelineLayoutEngine.dayBlocks(from: allTasks, on: date)
        let summary = TimelineLayoutEngine.computeEnergySummary(
            forTimedBlocks: blocks,
            dailyLimit: preferences.dailyEnergyLimit
        )
        let draining = blocks.filter { $0.energyPoints > 0 }
        let recharging = blocks.filter { $0.energyPoints < 0 }

        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    VStack(spacing: 12) {
                        Gauge(value: min(Double(summary.dailyLimit), Double(summary.netUsedPoints)), in: 0...Double(summary.dailyLimit)) {
                            Text("Daily Energy Load")
                                .structText(.headline, weight: .bold)
                        } currentValueLabel: {
                            Text("\(summary.netUsedPoints) / \(summary.dailyLimit) pts")
                                .structText(.title3, weight: .bold, monospacedDigits: true)
                        }
                        .gaugeStyle(.accessoryLinearCapacity)
                        .tint(summary.isOverloaded ? StructTheme.destructiveRed : TaskPaletteColor.sage.baseColor)

                        if summary.isOverloaded {
                            Label("Today exceeds your energy budget. Consider adding a recharging break or moving a block to Inbox.", systemImage: "exclamationmark.triangle.fill")
                                .structText(.caption, weight: .medium)
                                .foregroundStyle(StructTheme.destructiveRed)
                        } else {
                            Text("Drained: \(summary.drainedPoints) pts · Recharged: +\(summary.rechargedPoints) pts")
                                .structText(.caption, monospacedDigits: true)
                                .foregroundStyle(StructTheme.inkSecondary)
                        }

                        Stepper("Daily Limit: \(preferences.dailyEnergyLimit) pts", value: $preferences.dailyEnergyLimit, in: 30...250, step: 10)
                            .structText(.subheadline, weight: .medium)
                    }
                    .padding(18)
                    .background(StructTheme.elevatedSurface, in: .rect(cornerRadius: 20, style: .continuous))

                    if !draining.isEmpty {
                        energyBreakdownSection(title: "Draining Blocks", blocks: draining, isRecharge: false)
                    }

                    if !recharging.isEmpty {
                        energyBreakdownSection(title: "Recharging Blocks", blocks: recharging, isRecharge: true)
                    }
                }
                .padding(18)
            }
            .background(StructTheme.paperCanvas.ignoresSafeArea())
            .navigationTitle("Energy Monitor")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func energyBreakdownSection(title: String, blocks: [TimelineRenderBlock], isRecharge: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .structText(.subheadline, weight: .bold)
                .foregroundStyle(StructTheme.inkSecondary)

            ForEach(blocks) { block in
                HStack(spacing: 12) {
                    Circle()
                        .fill(TaskColorStyle(token: block.colorToken).badgeColor)
                        .frame(width: 30, height: 30)
                        .overlay {
                            Image(systemName: block.iconName)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white)
                        }

                    Text(block.title)
                        .structText(.subheadline, weight: .semibold)
                        .foregroundStyle(StructTheme.inkPrimary)

                    Spacer()

                    HStack(spacing: 3) {
                        Text(isRecharge ? "+\(abs(block.energyPoints))" : "-\(block.energyPoints)")
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .structText(.subheadline, weight: .bold, monospacedDigits: true)
                    .foregroundStyle(isRecharge ? StructTheme.energyRecharge : StructTheme.liveIndicator)
                }
                .padding(12)
                .background(StructTheme.elevatedSurface, in: .rect(cornerRadius: 16, style: .continuous))
            }
        }
    }
}
