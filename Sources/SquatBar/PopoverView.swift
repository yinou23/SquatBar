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

struct PopoverView: View {
    @ObservedObject var model: AppModel

    @State private var page: PopoverPage = .main
    @State private var confirmingQuit = false
    @State private var defaultCountText = ""

    private var t: L10n { L10n(lang: model.language) }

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
            combinedCurveChart(series: model.chartSeries, summary: model.chartSummary)
            Divider()

            VStack(spacing: 2) {
                navRow(t.stats) {
                    confirmingQuit = false
                    page = .stats
                }
                navRow(t.settings) {
                    confirmingQuit = false
                    defaultCountText = "\(model.defaultSquatCount)"
                    page = .settings
                }
                navRow(t.about) {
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
            subpageHeader(t.stats)
            Divider()

            periodStatsSection(title: t.last7Days, summary: model.lastWeekSummary)
            Divider()
            periodStatsSection(title: t.last30Days, summary: model.lastMonthSummary)
            Divider()

            VStack(alignment: .leading, spacing: 5) {
                Text(t.lifetime)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                VStack(spacing: 4) {
                    lifetimeRow(t.bestStreak, t.days(model.longestExerciseStreak))
                    lifetimeRow(t.bestAlive, t.days(model.longestSurvivalStreak))
                    lifetimeRow(t.totalSquats, "\(model.lifetimeSquats)")
                    lifetimeRow(t.totalScreen, formatDuration(model.lifetimeActiveSeconds))
                }
            }
        }
    }

    private func periodStatsSection(title: String, summary: PeriodSummary) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundColor(.secondary)
            VStack(spacing: 3) {
                lifetimeRow(t.chartSquats, "\(summary.squats)")
                lifetimeRow(t.chartScreen, formatDuration(summary.activeSeconds))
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
            subpageHeader(t.settings)
            Divider()

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 3) {
                    Text(t.defaultSquats)
                        .font(.caption)
                        .lineLimit(1)
                    Text(t.squatRateNote)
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

                HStack {
                    Text(t.chartDays)
                        .font(.caption)
                    Spacer()
                    Picker("", selection: $model.chartDays) {
                        Text(t.range7D).tag(7)
                        Text(t.range14D).tag(14)
                        Text(t.range30D).tag(30)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 118)
                    .controlSize(.mini)
                }

                HStack {
                    Text(t.language)
                        .font(.caption)
                    Spacer()
                    Picker("", selection: $model.language) {
                        ForEach(AppLanguage.allCases) { lang in
                            Text(lang.shortLabel).tag(lang)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 118)
                    .controlSize(.mini)
                }

                toggleRow(t.sound, isOn: $model.soundEnabled)
                toggleRow(
                    t.launchAtLogin,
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
            subpageHeader(t.about)
            Divider()

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text("SquatBar")
                        .font(.subheadline.bold())
                    Text("v\(appVersion)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                Text(t.aboutSummary)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(t.aboutMetrics.enumerated()), id: \.offset) { _, item in
                    metricRow(item.title, item.detail)
                }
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
                    Text(t.back)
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

            Text(t.back)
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

        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                HStack(spacing: 3) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 5, height: 5)
                    Text("\(summary.squats)")
                        .font(.caption2.bold().monospacedDigit())
                }

                HStack(spacing: 3) {
                    Circle()
                        .fill(Color.blue)
                        .frame(width: 5, height: 5)
                    Text(formatDuration(summary.activeSeconds))
                        .font(.caption2.bold().monospacedDigit())
                }

                Spacer()

                Text(t.rangeLabel(model.chartDays))
                    .font(.caption2)
                    .foregroundColor(.secondary)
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
                .lineStyle(StrokeStyle(lineWidth: 1.6, lineCap: .round))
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
            .frame(height: 64)
        }
    }

    private var statusSection: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Text(t.health(model.vitality))
                    .font(.headline.monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                Text(t.statusLabel(model.activityState, sittingMinutes: model.sittingMinutes))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            ProgressView(value: min(100.0, max(0.0, model.vitality)), total: 100.0)
                .tint(stageColor)
        }
    }

    private var checkInSection: some View {
        VStack(spacing: 5) {
            let count = model.defaultSquatCount
            let canDecrement = count > 5
            let canIncrement = count < 100

            let buttonHeight: CGFloat = 34
            let buttonRadius: CGFloat = 8

            HStack(spacing: 10) {
                Button {
                    model.checkIn(count: count)
                } label: {
                    Label(t.didSquats(count), systemImage: "bolt.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 8)
                        .frame(maxWidth: .infinity)
                        .frame(height: buttonHeight)
                        .background(Color.accentColor)
                        .cornerRadius(buttonRadius)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .hideFocusRing()

                HStack(spacing: 5) {
                    Button {
                        let next = max(5, count - 5)
                        model.defaultSquatCount = next
                        defaultCountText = "\(next)"
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(canDecrement ? .primary : .secondary.opacity(0.35))
                            .frame(width: buttonHeight, height: buttonHeight)
                            .background(Color.primary.opacity(canDecrement ? 0.1 : 0.04))
                            .cornerRadius(buttonRadius)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .hideFocusRing()
                    .disabled(!canDecrement)

                    Button {
                        let next = min(100, count + 5)
                        model.defaultSquatCount = next
                        defaultCountText = "\(next)"
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(canIncrement ? .primary : .secondary.opacity(0.35))
                            .frame(width: buttonHeight, height: buttonHeight)
                            .background(Color.primary.opacity(canIncrement ? 0.1 : 0.04))
                            .cornerRadius(buttonRadius)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .hideFocusRing()
                    .disabled(!canIncrement)
                }
            }

            if model.canUndoCheckIn, let undoneCount = model.lastUndoCount {
                HStack(spacing: 6) {
                    Text(t.logged(undoneCount))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Button(t.undo) {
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
            statCell(label: t.alive, value: t.days(model.survivalStreak))
            statCell(label: t.squats, value: "\(model.todaySquats)(\(model.todaySessions))", dotColor: .green)
            statCell(label: t.screen, value: formatDuration(model.todayActiveSeconds), dotColor: .blue)
        }
    }

    private func statCell(label: String, value: String, dotColor: Color? = nil) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.caption.bold().monospacedDigit())
                .lineLimit(1)
            HStack(spacing: 3) {
                if let dotColor {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 5, height: 5)
                }
                Text(label)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var quitFooter: some View {
        if confirmingQuit {
            HStack(spacing: 6) {
                Text(t.quitConfirm)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer()
                Button(t.cancel) {
                    confirmingQuit = false
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)

                Button(t.quit) {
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
                    Text(t.quitApp)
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

    private var stageColor: Color {
        switch model.stage {
        case .energetic: return .green
        case .worried: return .yellow
        case .squatTime: return .orange
        case .critical, .dead: return .red
        }
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.5"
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

private extension View {
    @ViewBuilder
    func hideFocusRing() -> some View {
        if #available(macOS 14.0, *) {
            self.focusEffectDisabled()
        } else {
            self
        }
    }
}
