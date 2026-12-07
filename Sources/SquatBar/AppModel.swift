import Foundation
import AppKit
import SquatBarCore

@MainActor
final class AppModel: ObservableObject {
    private static let soundEnabledKey = "SquatBar.soundEnabled"
    private static let defaultSquatCountKey = "SquatBar.defaultSquatCount"
    private static let languageKey = "SquatBar.language"
    private static let chartDaysKey = "SquatBar.chartDays"
    private static let saveIntervalSeconds: TimeInterval = 30.0

    @Published private(set) var vitality: Double = 100.0
    @Published private(set) var stage: VitalityStage = .energetic
    @Published private(set) var activityState: ActivityState = .counting
    @Published private(set) var sittingMinutes: Int = 0
    @Published private(set) var todaySquats: Int = 0
    @Published private(set) var todaySessions: Int = 0
    @Published private(set) var todayActiveSeconds: TimeInterval = 0
    @Published private(set) var exerciseStreak: Int = 0
    @Published private(set) var survivalStreak: Int = 0
    @Published private(set) var lifetimeSquats: Int = 0
    @Published private(set) var lifetimeActiveSeconds: TimeInterval = 0
    @Published private(set) var longestExerciseStreak: Int = 0
    @Published private(set) var longestSurvivalStreak: Int = 0
    @Published private(set) var lastWeekSummary: PeriodSummary = PeriodSummary()
    @Published private(set) var lastMonthSummary: PeriodSummary = PeriodSummary()
    @Published private(set) var chartSeries: [DailyStatPoint] = []
    @Published private(set) var chartSummary: PeriodSummary = PeriodSummary()
    @Published private(set) var menuBarIcon: NSImage = MenuBarIconRenderer.render(
        stage: .energetic, activityState: .counting, amplitude: 0, dotAlpha: 1.0, showNudge: false
    )
    @Published private(set) var canUndoCheckIn: Bool = false
    @Published private(set) var lastUndoCount: Int?
    @Published private(set) var launchAtLogin: Bool = false
    @Published private(set) var launchAtLoginError: String?

    @Published var soundEnabled: Bool {
        didSet {
            UserDefaults.standard.set(soundEnabled, forKey: Self.soundEnabledKey)
            reminderPolicy.soundEnabled = soundEnabled
        }
    }

    @Published var defaultSquatCount: Int {
        didSet {
            let clamped = min(100, max(1, defaultSquatCount))
            if clamped != defaultSquatCount {
                defaultSquatCount = clamped
                return
            }
            UserDefaults.standard.set(clamped, forKey: Self.defaultSquatCountKey)
        }
    }

    @Published var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: Self.languageKey)
        }
    }

    @Published var chartDays: Int {
        didSet {
            UserDefaults.standard.set(chartDays, forKey: Self.chartDaysKey)
            let now = Date()
            chartSeries = statsBook.dailySeries(lastDays: chartDays, endingAt: now)
            chartSummary = statsBook.summary(lastDays: chartDays, endingAt: now)
        }
    }

    @Published var testMode: Bool = false {
        didSet {
            guard testMode != oldValue else { return }
            if testMode {
                enterTestMode()
            } else {
                exitTestMode()
            }
        }
    }

    private struct RealStateSnapshot {
        let engineState: EngineState
        let reminderPolicy: ReminderPolicy
        let statsBook: StatsBook
    }

    private struct UndoSnapshot {
        let previousEngineState: EngineState
        let previousReminderPolicy: ReminderPolicy
        let dateKey: String
        let count: Int
    }

    private var engine: VitalityEngine
    private var reminderPolicy: ReminderPolicy
    private var statsBook: StatsBook
    private let store: StateStore
    private let sensor: ActivitySensing
    private let soundPlayer: SoundPlayer
    private let bannerPresenter = BannerPresenter()
    private var systemMonitor: SystemEventMonitor?
    private var logicTimer: Timer?
    private var animTimer: Timer?

    private var lastTickUptime: TimeInterval
    private var isAway: Bool = false
    private var awayStartedAt: Date?
    private var secondsSinceLastSave: TimeInterval = 0
    private var beatCycleOrigin: TimeInterval = ProcessInfo.processInfo.systemUptime
    private var lastRenderedAmplitude: CGFloat = -1
    private var lastRenderedDotAlpha: CGFloat = -1
    private var restFrameCounter: Int = 0
    private var savedRealSnapshot: RealStateSnapshot?
    private var undoSnapshot: UndoSnapshot?
    private var pendingGraceHitZeroDateKey: String?

    init(
        store: StateStore = FileJSONStore(),
        sensor: ActivitySensing = SystemActivitySensor(),
        soundPlayer: SoundPlayer = SoundPlayer()
    ) {
        self.store = store
        self.sensor = sensor
        self.soundPlayer = soundPlayer

        let savedSound: Bool
        if UserDefaults.standard.object(forKey: Self.soundEnabledKey) != nil {
            savedSound = UserDefaults.standard.bool(forKey: Self.soundEnabledKey)
        } else {
            savedSound = true
        }
        self.soundEnabled = savedSound

        let savedDefaultCount = UserDefaults.standard.integer(forKey: Self.defaultSquatCountKey)
        self.defaultSquatCount = (1...100).contains(savedDefaultCount) ? savedDefaultCount : 10

        let savedLangRaw = UserDefaults.standard.string(forKey: Self.languageKey) ?? AppLanguage.en.rawValue
        self.language = AppLanguage(rawValue: savedLangRaw) ?? .en

        let savedChartDays = UserDefaults.standard.integer(forKey: Self.chartDaysKey)
        self.chartDays = [7, 14, 30].contains(savedChartDays) ? savedChartDays : 7

        let now = Date()
        if let loaded = try? store.load() {
            self.statsBook = StatsBook(user: loaded.user, days: loaded.days)
            self.reminderPolicy = ReminderPolicy(
                soundEnabled: savedSound,
                lastDailyReminderDate: loaded.lastDailyReminderDate
            )
            var loadedEngine = VitalityEngine(state: EngineState(vitality: loaded.vitality))
            let offlineSeconds = now.timeIntervalSince(loaded.vitalityUpdatedAt)
            if offlineSeconds > 0 {
                loadedEngine.reconcileAbsence(seconds: offlineSeconds, constants: .normal)
            }
            self.engine = loadedEngine
        } else {
            self.statsBook = StatsBook()
            self.reminderPolicy = ReminderPolicy(soundEnabled: savedSound)
            self.engine = VitalityEngine(state: EngineState(vitality: 100.0))
        }

        self.lastTickUptime = ProcessInfo.processInfo.systemUptime
        self.launchAtLogin = LaunchAtLogin.isEnabled

        syncPublished(now: now)
        setupSystemMonitor()
        startTimers()
    }

    deinit {
        logicTimer?.invalidate()
        animTimer?.invalidate()
    }

    // MARK: - User actions

    func previewGain(count: Int) -> Double {
        engine.previewGain(.squat, count: count)
    }

    func checkIn(count: Int) {
        let now = Date()
        let dateKey = UTCDay.key(for: now)

        undoSnapshot = UndoSnapshot(
            previousEngineState: engine.state,
            previousReminderPolicy: reminderPolicy,
            dateKey: dateKey,
            count: count
        )

        let result = engine.checkIn(.squat, count: count)
        reminderPolicy.onCheckIn()
        statsBook.recordCheckIn(
            exercise: .squat,
            count: count,
            vitalityGain: result.actualVitalityGain,
            at: now
        )
        if !testMode {
            persistNow(at: now)
        }
        canUndoCheckIn = true
        lastUndoCount = count
        syncPublished(now: now)
    }

    func undoLastCheckIn() {
        guard let snap = undoSnapshot else { return }
        let now = Date()
        engine.state = snap.previousEngineState
        reminderPolicy = snap.previousReminderPolicy
        reminderPolicy.soundEnabled = soundEnabled
        statsBook.undoLastCheckIn(on: snap.dateKey, at: now)
        clearUndo()
        if !testMode {
            persistNow(at: now)
        }
        syncPublished(now: now)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try LaunchAtLogin.setEnabled(enabled)
            launchAtLogin = LaunchAtLogin.isEnabled
            launchAtLoginError = nil
        } catch {
            launchAtLogin = LaunchAtLogin.isEnabled
            launchAtLoginError = "Failed to update login item"
        }
    }

    func popoverDidOpen() {
        reminderPolicy.dismissDailyNudge()
        launchAtLogin = LaunchAtLogin.isEnabled
        syncPublished(now: Date())
    }

    func popoverDidClose() {
        clearUndo()
    }

    // MARK: - Test mode isolation

    private func enterTestMode() {
        let now = Date()
        persistNow(at: now)
        clearUndo()
        savedRealSnapshot = RealStateSnapshot(
            engineState: engine.state,
            reminderPolicy: reminderPolicy,
            statsBook: statsBook
        )
        engine = VitalityEngine(state: EngineState(vitality: 100.0))
        reminderPolicy = ReminderPolicy(soundEnabled: soundEnabled)
        syncPublished(now: now)
    }

    private func exitTestMode() {
        clearUndo()
        if let snap = savedRealSnapshot {
            engine.state = snap.engineState
            reminderPolicy = snap.reminderPolicy
            reminderPolicy.soundEnabled = soundEnabled
            statsBook = snap.statsBook
            savedRealSnapshot = nil
        }
        syncPublished(now: Date())
    }

    private func clearUndo() {
        undoSnapshot = nil
        canUndoCheckIn = false
        lastUndoCount = nil
    }

    // MARK: - Timers & system events

    private func setupSystemMonitor() {
        systemMonitor = SystemEventMonitor(
            onAway: { [weak self] in
                Task { @MainActor in self?.handleAway() }
            },
            onReturn: { [weak self] in
                Task { @MainActor in self?.handleReturn() }
            },
            onTerminate: { [weak self] in
                Task { @MainActor in self?.handleTerminate() }
            }
        )
    }

    private func startTimers() {
        let logic = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.handleTick() }
        }
        RunLoop.main.add(logic, forMode: .common)
        logicTimer = logic

        // Lightweight animation timer (~15 fps during the ~0.48s Lub-Dub beat window;
        // skips redundant redraws during flat rest and pauses completely when idle/dead).
        let anim = Timer(timeInterval: 1.0 / 15.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.handleAnimationTick() }
        }
        RunLoop.main.add(anim, forMode: .common)
        animTimer = anim
    }

    private func handleAnimationTick() {
        // Static icon when paused, recovering, away, or dead (0%): zero redraws
        guard activityState.isCounting, let cycle = MenuBarIconRenderer.cycleDuration(for: stage) else {
            return
        }

        let nowUptime = ProcessInfo.processInfo.systemUptime
        let elapsed = (nowUptime - beatCycleOrigin).truncatingRemainder(dividingBy: cycle)
        let amp = MenuBarIconRenderer.beatAmplitude(elapsedInCycle: elapsed)
        let inBeatWindow = elapsed < MenuBarIconRenderer.beatDuration

        if !inBeatWindow {
            // During flat rest: render once when settling to 0, then throttle breathing dot to ~5 fps
            restFrameCounter += 1
            if lastRenderedAmplitude == 0.0 && restFrameCounter % 3 != 0 {
                return
            }
        } else {
            restFrameCounter = 0
        }

        let alpha = MenuBarIconRenderer.breathingAlpha(at: nowUptime)
        guard abs(amp - lastRenderedAmplitude) >= 0.01 || abs(alpha - lastRenderedDotAlpha) >= 0.03 else {
            return
        }

        lastRenderedAmplitude = amp
        lastRenderedDotAlpha = alpha
        menuBarIcon = MenuBarIconRenderer.render(
            stage: stage,
            activityState: activityState,
            amplitude: amp,
            dotAlpha: alpha,
            showNudge: reminderPolicy.isDailyNudgeActive
        )
    }

    private func handleAway() {
        guard !isAway else { return }
        let now = Date()
        isAway = true
        awayStartedAt = now
        engine.state.activityState = .away
        if !testMode {
            persistNow(at: now)
        }
        syncPublished(now: now)
    }

    private func handleReturn() {
        guard isAway else { return }
        let now = Date()
        isAway = false
        if let started = awayStartedAt {
            let elapsed = now.timeIntervalSince(started)
            if elapsed > 0 {
                let constants: TimeConstants = testMode ? .test : .normal
                engine.reconcileAbsence(seconds: elapsed, constants: constants)
            }
        }
        awayStartedAt = nil
        lastTickUptime = ProcessInfo.processInfo.systemUptime
        if !testMode {
            persistNow(at: now)
        }
        syncPublished(now: now)
    }

    private func handleTerminate() {
        if testMode {
            exitTestMode()
        }
        persistNow(at: Date())
    }

    private func handleTick() {
        let nowUptime = ProcessInfo.processInfo.systemUptime
        let dt = nowUptime - lastTickUptime
        lastTickUptime = nowUptime
        guard dt > 0 else { return }

        let now = Date()
        let constants: TimeConstants = testMode ? .test : .normal
        let sample = sensor.sample(isAway: isAway)

        let engineEvents = engine.tick(sample: sample, dt: dt, constants: constants)

        if !testMode {
            if engine.state.activityState.isCounting {
                statsBook.recordActive(seconds: dt, at: now)
            }
            if engineEvents.contains(.hitZero) {
                let newlySet = statsBook.recordHitZero(at: now)
                if newlySet && engine.state.gracePeriodHitZero {
                    pendingGraceHitZeroDateKey = UTCDay.key(for: now)
                }
            }
            if engineEvents.contains(.revertedGraceHitZero), let key = pendingGraceHitZeroDateKey {
                statsBook.revertHitZero(on: key, at: now)
                pendingGraceHitZeroDateKey = nil
                persistNow(at: now)
            }
            if !engine.state.gracePeriodHitZero {
                pendingGraceHitZeroDateKey = nil
            }
        }

        let todayCount = statsBook.record(for: now).squatCount
        let reminderEvents = reminderPolicy.evaluate(
            engineState: engine.state,
            engineEvents: engineEvents,
            todaySquatCount: todayCount,
            now: now,
            dt: dt,
            constants: constants
        )

        for event in reminderEvents {
            switch event {
            case .playSound(let name, let times):
                soundPlayer.play(named: name, times: times)
            case .showBanner(let kind):
                let t = L10n(lang: language)
                switch kind {
                case .lowHealth(let pct):
                    bannerPresenter.show(
                        title: t.lowHealthBannerTitle(pct),
                        message: t.lowHealthBannerBody,
                        accent: .red
                    )
                case .dailyReminder:
                    bannerPresenter.show(
                        title: t.dailyBannerTitle,
                        message: t.dailyBannerBody,
                        accent: .orange
                    )
                }
            case .dailyNudge:
                if !testMode {
                    persistNow(at: now)
                }
            }
        }

        if !testMode {
            secondsSinceLastSave += dt
            if secondsSinceLastSave >= Self.saveIntervalSeconds {
                persistNow(at: now)
            }
        }

        syncPublished(now: now)
    }

    private func persistNow(at now: Date) {
        guard !testMode else { return }
        secondsSinceLastSave = 0
        let persisted = PersistedState(
            schemaVersion: PersistedState.currentSchemaVersion,
            user: statsBook.user,
            vitality: engine.state.vitality,
            vitalityUpdatedAt: now,
            lastDailyReminderDate: reminderPolicy.lastDailyReminderDate,
            days: statsBook.days
        )
        try? store.save(persisted)
    }

    private func syncPublished(now: Date) {
        vitality = engine.state.vitality
        stage = engine.state.stage
        activityState = engine.state.activityState
        sittingMinutes = Int(engine.state.sittingSeconds / 60.0)

        let today = statsBook.record(for: now)
        todaySquats = today.squatCount
        todaySessions = today.sessionCount
        todayActiveSeconds = today.activeSeconds
        exerciseStreak = statsBook.exerciseStreak(at: now)
        survivalStreak = statsBook.survivalStreak(at: now)
        lifetimeSquats = statsBook.lifetimeSquats
        lifetimeActiveSeconds = statsBook.lifetimeActiveSeconds
        longestExerciseStreak = statsBook.longestExerciseStreak
        longestSurvivalStreak = statsBook.longestSurvivalStreak
        lastWeekSummary = statsBook.summary(lastDays: 7, endingAt: now)
        lastMonthSummary = statsBook.summary(lastDays: 30, endingAt: now)
        chartSeries = statsBook.dailySeries(lastDays: chartDays, endingAt: now)
        chartSummary = statsBook.summary(lastDays: chartDays, endingAt: now)

        let amp: CGFloat
        let alpha: CGFloat
        if activityState.isCounting, let cycle = MenuBarIconRenderer.cycleDuration(for: stage) {
            let nowUptime = ProcessInfo.processInfo.systemUptime
            let elapsed = (nowUptime - beatCycleOrigin).truncatingRemainder(dividingBy: cycle)
            amp = MenuBarIconRenderer.beatAmplitude(elapsedInCycle: elapsed)
            alpha = MenuBarIconRenderer.breathingAlpha(at: nowUptime)
        } else {
            amp = 0.0
            alpha = 1.0
        }
        lastRenderedAmplitude = amp
        lastRenderedDotAlpha = alpha

        menuBarIcon = MenuBarIconRenderer.render(
            stage: stage,
            activityState: activityState,
            amplitude: amp,
            dotAlpha: alpha,
            showNudge: reminderPolicy.isDailyNudgeActive
        )
    }
}
