import SwiftUI
import AppKit
import SquatBarCore

struct PopoverView: View {
    @ObservedObject var model: AppModel

    @State private var showStats = false
    @State private var confirmingQuit = false
    @State private var defaultCountText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if showStats {
                statsMenuView
            } else {
                mainView
            }
        }
        .padding(12)
        .frame(width: 248)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear {
            defaultCountText = "\(model.defaultSquatCount)"
            showStats = false
            confirmingQuit = false
        }
        .onDisappear {
            commitDefaultCount()
            showStats = false
            confirmingQuit = false
        }
    }

    private var mainView: some View {
        VStack(alignment: .leading, spacing: 10) {
            statusSection
            checkInSection
            Divider()
            statsRow
            Divider()
            settingsSection
        }
    }

    private var statsMenuView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button {
                    showStats = false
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

                Text("Stats")
                    .font(.headline)

                Spacer()

                // Balance spacing for centered title
                Text("Back")
                    .font(.caption)
                    .opacity(0)
            }

            Divider()

            periodSection(title: "Last 7 days", summary: model.lastWeekSummary)
            Divider()
            periodSection(title: "Last 30 days", summary: model.lastMonthSummary)
            Divider()

            VStack(alignment: .leading, spacing: 5) {
                Text("Lifetime")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                HStack(spacing: 0) {
                    statCell(label: "Best stk", value: "\(model.longestExerciseStreak)d")
                    statCell(label: "Best live", value: "\(model.longestSurvivalStreak)d")
                    statCell(label: "Total sq", value: "\(model.lifetimeSquats)")
                    statCell(label: "Screen", value: formatDuration(model.lifetimeActiveSeconds))
                }
            }
        }
    }

    private func periodSection(title: String, summary: PeriodSummary) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundColor(.secondary)
            HStack {
                HStack(spacing: 4) {
                    Text("Squats")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("\(summary.squats)")
                        .font(.caption.bold().monospacedDigit())
                }
                Spacer()
                HStack(spacing: 4) {
                    Text("Screen")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(formatDuration(summary.activeSeconds))
                        .font(.caption.bold().monospacedDigit())
                }
            }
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
            statCell(label: "Streak", value: "\(model.exerciseStreak)d")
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

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 4) {
                Text("Default squats")
                    .font(.caption)
                Text("(1 sq = 5%)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Spacer()
                TextField("10", text: $defaultCountText)
                    .textFieldStyle(.roundedBorder)
                    .font(.caption.monospacedDigit())
                    .multilineTextAlignment(.trailing)
                    .frame(width: 48)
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

            Divider()

            Button {
                confirmingQuit = false
                showStats = true
            } label: {
                HStack {
                    Text("Stats")
                        .font(.caption)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 2)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Divider()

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
