import Foundation
import Observation
import StayLitCore

@MainActor
@Observable
final class AppModel {
    private let controller: StayLitController
    private let appRuleMonitor: AppRuleMonitor
    private let batteryMonitor: BatteryMonitor
    private let settingsStore: any SettingsStoring
    private let clock: any StayLitClock
    let launchAtLogin: LaunchAtLoginManager

    private(set) var effectiveState: EffectiveState
    private(set) var heldAssertionMode: SleepMode?
    private(set) var lastAssertionError: String?
    private(set) var sleepMode: SleepMode
    private(set) var appRules: [AppRule]
    private(set) var batteryGuard: BatteryGuardConfig
    private(set) var powerState: PowerState
    private(set) var manualTrigger: ManualTrigger
    private(set) var runningApps: Set<RunningApp>
    private(set) var launchAtLoginState: LaunchAtLoginState
    private(set) var launchAtLoginError: String?

    /// Duration most recently requested; meaningful only while `manualTrigger` is active.
    private var requestedDuration: KeepAwakeDuration?
    /// Battery threshold to restore when the user switches the threshold back on.
    @ObservationIgnored
    private(set) var lastBatteryThreshold = 20

    /// Duration choice behind the active manual trigger, or `nil` when manual Keep-Awake is off.
    var activeManualDuration: KeepAwakeDuration? {
        manualTrigger.isActive ? requestedDuration : nil
    }

    var visualState: MenuBarVisualState {
        MenuBarVisualState.resolve(
            effectiveState: effectiveState,
            heldAssertionMode: heldAssertionMode,
            lastAssertionError: lastAssertionError
        )
    }

    @ObservationIgnored
    var onVisualStateChange: (@MainActor (MenuBarVisualState, EffectiveState) -> Void)?

    init(
        settingsStore: any SettingsStoring = UserDefaultsSettingsStore(),
        launchAtLogin: LaunchAtLoginManager = LaunchAtLoginManager(),
        clock: any StayLitClock = SystemClock()
    ) {
        self.settingsStore = settingsStore
        self.launchAtLogin = launchAtLogin
        self.clock = clock

        let initialSettings = settingsStore.load()
        let engine = StayLitEngine(
            sleepMode: initialSettings.sleepMode,
            appRules: initialSettings.appRules,
            batteryGuard: initialSettings.batteryGuard
        )
        let controller = StayLitController(
            engine: engine,
            powerController: PowerAssertionController(),
            timerScheduler: WallClockTimerScheduler(clock: clock),
            clock: clock
        )
        self.controller = controller
        self.batteryMonitor = BatteryMonitor(controller: controller)
        self.appRuleMonitor = AppRuleMonitor(controller: controller)

        self.effectiveState = controller.effectiveState
        self.heldAssertionMode = controller.heldAssertionMode
        self.lastAssertionError = controller.lastAssertionError
        self.sleepMode = controller.engine.sleepMode
        self.appRules = controller.engine.appRules
        self.batteryGuard = controller.engine.batteryGuard
        self.powerState = controller.engine.powerState
        self.manualTrigger = controller.engine.manualTrigger
        self.runningApps = controller.engine.runningApps
        self.launchAtLoginState = launchAtLogin.currentState()

        controller.onStateChange = { [weak self] _ in
            self?.syncFromController(notifyStatusItem: true)
        }
        controller.onObservedInputsChange = { [weak self] in
            self?.syncFromController(notifyStatusItem: false)
        }
    }

    func start() {
        // Seed power source before running apps so Battery Guard takes precedence immediately on launch.
        batteryMonitor.start()
        appRuleMonitor.start()
        syncFromController(notifyStatusItem: true)
    }

    func shutdown() {
        appRuleMonitor.stop()
        batteryMonitor.stop()
        controller.shutdown()
        syncFromController(notifyStatusItem: false)
    }

    func startManual(duration: KeepAwakeDuration) {
        requestedDuration = duration
        controller.startManual(duration: duration)
        syncFromController(notifyStatusItem: true)
    }

    func stopManual() {
        controller.stopManual()
        syncFromController(notifyStatusItem: true)
    }

    func toggleManual(defaultDuration: KeepAwakeDuration = .indefinite) {
        requestedDuration = defaultDuration
        controller.toggleManual(defaultDuration: defaultDuration)
        syncFromController(notifyStatusItem: true)
    }

    func setSleepMode(_ mode: SleepMode) {
        guard mode != sleepMode else {
            return
        }
        controller.setSleepMode(mode)
        syncFromController(notifyStatusItem: true)
        persistCurrentSettings()
    }

    func setBatteryGuard(_ config: BatteryGuardConfig) {
        guard config != batteryGuard else {
            return
        }
        if let threshold = config.minimumBatteryPercentage ?? batteryGuard.minimumBatteryPercentage {
            lastBatteryThreshold = threshold
        }
        controller.setBatteryGuard(config)
        syncFromController(notifyStatusItem: true)
        persistCurrentSettings()
    }

    func addAppRule(_ rule: AppRule) {
        // A rule for StayLit itself would keep the Mac awake whenever StayLit runs.
        guard rule.bundleIdentifier != Bundle.main.bundleIdentifier,
              !appRules.contains(where: { $0.bundleIdentifier == rule.bundleIdentifier }) else {
            return
        }
        let updated = sortAppRules(appRules + [rule])
        controller.setAppRules(updated)
        syncFromController(notifyStatusItem: true)
        persistCurrentSettings()
    }

    func updateAppRule(_ rule: AppRule) {
        guard let index = appRules.firstIndex(where: { $0.bundleIdentifier == rule.bundleIdentifier }),
              appRules[index] != rule else {
            return
        }
        var updated = appRules
        updated[index] = rule
        updated = sortAppRules(updated)
        controller.setAppRules(updated)
        syncFromController(notifyStatusItem: true)
        persistCurrentSettings()
    }

    func removeAppRule(bundleIdentifier: String) {
        let updated = appRules.filter { $0.bundleIdentifier != bundleIdentifier }
        guard updated.count != appRules.count else {
            return
        }
        controller.setAppRules(updated)
        syncFromController(notifyStatusItem: true)
        persistCurrentSettings()
    }

    func retryAssertion() {
        controller.setSleepMode(controller.engine.sleepMode)
        syncFromController(notifyStatusItem: true)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        var registerError: String?
        do {
            try launchAtLogin.setEnabled(enabled)
        } catch {
            registerError = error.localizedDescription
        }
        let updatedState = launchAtLogin.currentState()
        launchAtLoginState = updatedState
        // SMAppService.register() can throw Operation not permitted while moving status to .requiresApproval.
        if enabled && updatedState == .requiresApproval {
            launchAtLoginError = nil
        } else {
            launchAtLoginError = registerError
        }
    }

    /// Re-reads the login item status, keeping any error visible until the status changes or `clearingError` is set.
    func refreshLaunchAtLoginState(clearingError: Bool = false) {
        let updatedState = launchAtLogin.currentState()
        if clearingError || updatedState != launchAtLoginState {
            launchAtLoginError = nil
        }
        launchAtLoginState = updatedState
    }

    func remainingManualTime(at now: Date) -> TimeInterval? {
        manualTrigger.remainingTime(at: now)
    }

    func now() -> Date {
        clock.now
    }

    private func syncFromController(notifyStatusItem: Bool) {
        let engine = controller.engine
        let newEffective = controller.effectiveState
        let newHeld = controller.heldAssertionMode
        let newError = controller.lastAssertionError

        if effectiveState != newEffective {
            effectiveState = newEffective
        }
        if heldAssertionMode != newHeld {
            heldAssertionMode = newHeld
        }
        if lastAssertionError != newError {
            lastAssertionError = newError
        }
        if sleepMode != engine.sleepMode {
            sleepMode = engine.sleepMode
        }
        if appRules != engine.appRules {
            appRules = engine.appRules
        }
        if batteryGuard != engine.batteryGuard {
            batteryGuard = engine.batteryGuard
        }
        if powerState != engine.powerState {
            powerState = engine.powerState
        }
        if manualTrigger != engine.manualTrigger {
            manualTrigger = engine.manualTrigger
        }
        if runningApps != engine.runningApps {
            runningApps = engine.runningApps
        }

        if notifyStatusItem {
            onVisualStateChange?(visualState, effectiveState)
        }
    }

    private func persistCurrentSettings() {
        settingsStore.save(
            StayLitSettings(
                sleepMode: controller.engine.sleepMode,
                appRules: controller.engine.appRules,
                batteryGuard: controller.engine.batteryGuard
            )
        )
    }

    private func sortAppRules(_ rules: [AppRule]) -> [AppRule] {
        rules.sorted { lhs, rhs in
            let comparison = lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName)
            if comparison != .orderedSame {
                return comparison == .orderedAscending
            }
            return lhs.bundleIdentifier < rhs.bundleIdentifier
        }
    }
}
