import SwiftUI
import AppKit
import Charts
import SquatBarCore

private enum PopoverPage {
    case main
    case stats
    case settings
    case about
}

private enum StatsRange: String, CaseIterable {
    case week = "7D"
    case month = "30D"
}

struct PopoverView: View {
    @ObservedObject var model: AppModel

    @State private var page: PopoverPage = .main
    @State private var statsRange: StatsRange = .week
    @State private var confirmingQuit = false
    @State private var defaultCountText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch page {
            case .main:
                mainView
            case .stats:
                statsMenuView
            case .settings:
                settingsMenuView
            case .about:
                aboutMenuView
            }
        }
        .padding(11)
        .frame(width: 220)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear {
            defaultCountText = "\(model.defaultSquatCount)"
            page = .main
            confirmingQuit = false
        }
        .onDisappear {
            commitDefaultCount()
            page = .main
            confirmingQuit = false
        }
    }

    // MARK: - Main Page

    private var mainView: some View {
        VStack(alignment: .leading, spacing: 10) {
            statusSection
            checkInSection
            Divider()
            statsRow
            Divider()

            VStack(spacing: 2) {
                navRow("Stats") {
                    confirmingQuit = false
                    page = .stats
                }
                navRow("Settings") {
                    confirmingQuit = false
                    defaultCountText = "\(model.defaultSquatCount)"
                    page = .settings
                }
                navRow("About") {
                    confirmingQuit = false
                    page = .about
                }
            }

            Divider()
            quitFooter
        }
    }

    // MARK: - Stats Page

    private var statsMenuView: some View {
        VStack(alignment: .leading, spacing: 10) {
            subpageHeader("Stats")
            Divider()

            Picker("", selection: $statsRange) {
                ForEach(StatsRange.allCases, id: \.self) { range in
                    Text(range.rawValue).tag(range)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)

            let series = (statsRange == .week) ? model.lastWeekSeries : model.lastMonthSeries
            let summary = (statsRange == .week) ? model.lastWeekSummary : model.lastMonthSummary

            combinedCurveChart(series: series, summary: summary)

            Divider()

            VStack(alignment: .leading, spacing: 5) {
                Text("Lifetime")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                VStack(spacing: 4) {
                    lifetimeRow("Best streak", "\(model.longestExerciseStreak)d")
                    lifetimeRow("Best alive", "\(model.longestSurvivalStreak)d")
                    lifetimeRow("Total squats", "\(model.lifetimeSquats)")
                    lifetimeRow("Total screen", formatDuration(model.lifetimeActiveSeconds))
                }
            }
        }
    }

    private func lifetimeRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .font(.caption.bold().monospacedDigit())
        }
    }

    // MARK: - Settings Page

    private var settingsMenuView: some View {
        VStack(alignment: .leading, spacing: 10) {
            subpageHeader("Settings")
            Divider()

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 3) {
                    Text("Default squats")
                        .font(.caption)
                        .lineLimit(1)
                    Text("(1 sq=5%)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    TextField("10", text: $defaultCountText)
                        .textFieldStyle(.roundedBorder)
                        .font(.caption.monospacedDigit())
                        .multilineTextAlignment(.trailing)
                        .frame(width: 44)
                        .onChange(of: defaultCountText) { newValue in
                            let digits = newValue.filter { $0.isNumber }
                            if digits != newValue {
                                defaultCountText = digits
                            }
                            if let parsed = Int(digits) {
                                let clamped = min(100, max(1, parsed))
                                if parsed > 100 {
                                    defaultCountText = "100"
                                }
                                model.defaultSquatCount = clamped
                            }
                        }
                        .onSubmit {
                            commitDefaultCount()
                        }
                }

                toggleRow("Sound", isOn: $model.soundEnabled)
                toggleRow(
                    "Launch at login",
                    isOn: Binding(
                        get: { model.launchAtLogin },
                        set: { model.setLaunchAtLogin($0) }
                    )
                )

                if let err = model.launchAtLoginError {
                    Text(err)
                        .font(.caption2)
                        .foregroundColor(.red)
                }
            }
        }
    }

    // MARK: - About Page

    private var aboutMenuView: some View {
        VStack(alignment: .leading, spacing: 10) {
            subpageHeader("About")
            Divider()

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text("SquatBar")
                        .font(.subheadline.bold())
                    Text("v\(appVersion)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                Text("A lightweight menu bar companion that tracks sitting time as health and nudges you to take squat breaks.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                metricRow("Health", "Drains 1%/min while active. Pauses after 3m idle (+3% refund); recovers 1%/min after 10m away.")
                metricRow("Squats", "1 squat restores +5% health (capped at 100%).")
                metricRow("Streak", "Consecutive active days with at least 1 squat.")
                metricRow("Alive", "Consecutive active days without hitting 0% health.")
                metricRow("Screen", "Active computer & video time per UTC day. Offline days don't break streaks.")
            }
        }
    }

    private func metricRow(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.caption.bold())
            Text(detail)
                .font(.caption2)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Shared Components

    private func subpageHeader(_ title: String) -> some View {
        HStack {
            Button {
                commitDefaultCount()
                page = .main
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "chevron.left")
                        .font(.caption.bold())
                    Text("Back")
                        .font(.caption)
                }
                .foregroundColor(.secondary)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer()

            Text(title)
                .font(.headline)

            Spacer()

            Text("Back")
                .font(.caption)
                .opacity(0)
        }
    }

    private func navRow(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(.caption)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func combinedCurveChart(
        series: [DailyStatPoint],
        summary: PeriodSummary
    ) -> some View {
        let maxSquats = max(Double(series.map(\.squats).max() ?? 0), 1.0)
        let maxMinutes = max(series.map(\.activeMinutes).max() ?? 0, 1.0)

        struct ChartEntry: Identifiable {
            let id: String
            let date: Date
            let metric: String
            let normalizedValue: Double
        }

        let entries: [ChartEntry] = series.flatMap { pt in
            [
                ChartEntry(
                    id: "\(pt.id)-sq",
                    date: pt.date,
                    metric: "Squats",
                    normalizedValue: Double(pt.squats) / maxSquats
                ),
                ChartEntry(
                    id: "\(pt.id)-sc",
                    date: pt.date,
                    metric: "Screen",
                    normalizedValue: pt.activeMinutes / maxMinutes
                )
            ]
        }

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                HStack(spacing: 4) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 6, height: 6)
                    Text("Squats")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Text("\(summary.squats)")
                        .font(.caption.bold().monospacedDigit())
                }

                Spacer()

                HStack(spacing: 4) {
                    Circle()
                        .fill(Color.blue)
                        .frame(width: 6, height: 6)
                    Text("Screen")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Text(formatDuration(summary.activeSeconds))
                        .font(.caption.bold().monospacedDigit())
                }
            }

            Chart(entries) { entry in
                AreaMark(
                    x: .value("Day", entry.date),
                    y: .value("Value", entry.normalizedValue),
                    stacking: .unstacked
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(by: .value("Metric", entry.metric))
                .opacity(0.14)

                LineMark(
                    x: .value("Day", entry.date),
                    y: .value("Value", entry.normalizedValue)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(by: .value("Metric", entry.metric))
                .lineStyle(StrokeStyle(lineWidth: 1.8, lineCap: .round))
            }
            .chartForegroundStyleScale([
                "Squats": Color.green,
                "Screen": Color.blue
            ])
            .chartLegend(.hidden)
            .chartYScale(domain: 0...1.15)
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(values: [0.0, 0.5, 1.0]) {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2]))
                        .foregroundStyle(Color.secondary.opacity(0.22))
                }
            }
            .frame(height: 86)
        }
    }

    private var statusSection: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Text("Health \(Int(model.vitality.rounded()))%")
                    .font(.headline.monospacedDigit())
                Spacer()
                Text(statusRightLabel)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            ProgressView(value: model.vitality, total: 100.0)
                .tint(stageColor)
        }
    }

    private var checkInSection: some View {
        VStack(spacing: 5) {
            let count = model.defaultSquatCount
            let squatWord = count == 1 ? "squat" : "squats"
            let canDecrement = count > 5
            let canIncrement = count < 100

            HStack(spacing: 10) {
                Button {
                    model.checkIn(count: count)
                } label: {
                    Label("Did \(count) \(squatWord)!", systemImage: "bolt.fill")
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 3)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)

                HStack(spacing: 5) {
                    Button {
                        let next = max(5, count - 5)
                        model.defaultSquatCount = next
                        defaultCountText = "\(next)"
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(canDecrement ? .primary : .secondary.opacity(0.35))
                            .frame(width: 22, height: 22)
                            .background(Color.primary.opacity(canDecrement ? 0.1 : 0.04))
                            .cornerRadius(5)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!canDecrement)
                    .help("Decrease by 5")

                    Button {
                        let next = min(100, count + 5)
                        model.defaultSquatCount = next
                        defaultCountText = "\(next)"
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(canIncrement ? .primary : .secondary.opacity(0.35))
                            .frame(width: 22, height: 22)
                            .background(Color.primary.opacity(canIncrement ? 0.1 : 0.04))
                            .cornerRadius(5)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!canIncrement)
                    .help("Increase by 5")
                }
            }

            if model.canUndoCheckIn, let undoneCount = model.lastUndoCount {
                HStack(spacing: 6) {
                    Text("+\(undoneCount) logged")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Button("Undo") {
                        model.undoLastCheckIn()
                    }
                    .buttonStyle(.link)
                    .font(.caption2)
                }
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }

    private var statsRow: some View {
        HStack(spacing: 0) {
            statCell(label: "Alive", value: "\(model.survivalStreak)d")
            statCell(label: "Squats", value: "\(model.todaySquats)(\(model.todaySessions))")
            statCell(label: "Screen", value: formatDuration(model.todayActiveSeconds))
        }
    }

    private func statCell(label: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.caption.bold().monospacedDigit())
                .lineLimit(1)
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var quitFooter: some View {
        if confirmingQuit {
            HStack(spacing: 8) {
                Text("Quit SquatBar?")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                Button("Cancel") {
                    confirmingQuit = false
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .controlSize(.mini)
            }
        } else {
            HStack {
                Button {
                    confirmingQuit = true
                } label: {
                    Text("Quit SquatBar")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.vertical, 2)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer()
                Text("v\(appVersion)")
                    .font(.caption2)
                    .foregroundColor(.secondary.opacity(0.7))
            }
        }
    }

    private func commitDefaultCount() {
        if let parsed = Int(defaultCountText) {
            let clamped = min(100, max(1, parsed))
            model.defaultSquatCount = clamped
            defaultCountText = "\(clamped)"
        } else {
            defaultCountText = "\(model.defaultSquatCount)"
        }
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Text(title)
                .font(.caption)
            Spacer()
            Toggle("", isOn: isOn)
                .toggleStyle(.switch)
                .labelsHidden()
                .controlSize(.mini)
        }
    }

    private var statusRightLabel: String {
        switch model.activityState {
        case .counting: return "\(model.sittingMinutes)m"
        case .countingVideo: return "Video · \(model.sittingMinutes)m"
        case .paused: return "Paused"
        case .recovering: return "Recovering"
        case .away: return "Away"
        }
    }

    private var stageColor: Color {
        switch model.stage {
        case .energetic: return .green
        case .worried: return .yellow
        case .squatTime: return .orange
        case .critical, .dead: return .red
        }
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let totalMinutes = Int(seconds / 60.0)
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours == 0 {
            return "\(minutes)m"
        }
        return "\(hours)h\(minutes)m"
    }
}
