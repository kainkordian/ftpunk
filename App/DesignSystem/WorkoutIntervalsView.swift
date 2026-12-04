import SwiftUI
import FTPunkDomain

/// One inspectable profile and step table shared by details and the pre-flight checklist.
struct WorkoutIntervalsView: View {
    let plan: TrainingPlan
    var intensity = 100
    var showValues = true
    var chartHeight: CGFloat = 160
    @State private var selectedStep: Int?
    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            WorkoutProfileChart(plan: plan, intensity: intensity, height: chartHeight, selectedStep: $selectedStep, showsAxis: true, showsValues: showValues)
                .padding(.top, 28)
            stepList(plan, showValues: showValues)
        }
    }

    /// Name, then duration, % FTP and watts in fixed-width columns. Hovering or tapping a row highlights its bar.
    private func stepList(_ plan: TrainingPlan, showValues: Bool) -> some View {
        let steps = WorkoutPreview.steps(for: plan, intensity: intensity, showValues: showValues)
        return Grid(alignment: .trailing, horizontalSpacing: Space.m, verticalSpacing: 0) {
            ForEach(steps, id: \.index) { step in
                GridRow {
                    HStack(spacing: Space.s) {
                        RoundedRectangle(cornerRadius: 3).fill(step.zone.map(ZonePalette.color(for:)) ?? Theme.secondary.opacity(0.5))
                            .frame(width: 12, height: 12).accessibilityHidden(true)
                        Text(step.name).ftpText(.subheadline)
                    }.gridColumnAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                    Text(step.durationText).frame(minWidth: 44, alignment: .trailing)
                    if showValues {
                        Text(step.percentText ?? "").frame(minWidth: 64, alignment: .trailing)
                        Text(step.wattsText).frame(minWidth: 72, alignment: .trailing)
                    }
                }
                .ftpText(.subheadline).monospacedDigit()
                .padding(.vertical, Space.s).frame(minHeight: 36)
                .background(selectedStep == step.index ? Theme.accent.opacity(0.12) : Color.clear)
                .contentShape(Rectangle())
                .onHover { selectedStep = $0 ? step.index : (selectedStep == step.index ? nil : selectedStep) }
                .onTapGesture { selectedStep = selectedStep == step.index ? nil : step.index }
                .accessibilityElement(children: .ignore).accessibilityLabel(step.spokenText)
                Divider().gridCellColumns(showValues ? 4 : 2)
            }
        }
    }
}
