import Foundation

/// Coordinates `StayLitEngine` with power assertion, one-shot timer, and clock side effects.
@MainActor
public final class StayLitController {
    /// Underlying pure state engine.
    public private(set) var engine: StayLitEngine

    /// Most recently evaluated effective state.
    ///
    /// This is the desired state; check `heldAssertionMode` for whether sleep is really being prevented.
    public private(set) var effectiveState: EffectiveState

    /// Description of the most recent assertion activation error, if any.
    public private(set) var lastAssertionError: String?

    /// Mode of the power assertion actually held, or `nil` if none is held.
    ///
    /// Differs from `effectiveState.desiredAssertionMode` when activation failed.
    public var heldAssertionMode: SleepMode? { powerController.activeMode }

    /// Invoked whenever `effectiveState` or `lastAssertionError` changes.
    public var onStateChange: (@MainActor (EffectiveState) -> Void)?

    /// Invoked after the engine's `powerState` or `runningApps` changes, even if `effectiveState` does not.
    ///
    /// For refreshing displayed values only; use `onStateChange` to react to keep-awake changes.
    public var onObservedInputsChange: (@MainActor () -> Void)?

    private let powerController: any PowerAssertionControlling
    private let timerScheduler: any TimerScheduling
    private let clock: any StayLitClock
    private var scheduledDeadline: Date?
    private var isShutDown = false

    /// Creates a controller and reconciles initial state against the injected dependencies.
    public init(
        engine: StayLitEngine = StayLitEngine(),
        powerController: any PowerAssertionControlling,
        timerScheduler: any TimerScheduling,
        clock: any StayLitClock = SystemClock()
    ) {
        self.engine = engine
        self.powerController = powerController
        self.timerScheduler = timerScheduler
        self.clock = clock
        self.effectiveState = .idle
        reconcile(notifying: false)
    }

    /// Starts manual Keep-Awake for the requested duration.
    public func startManual(duration: KeepAwakeDuration) {
        engine.startManual(duration: duration, at: clock.now)
        reconcile()
    }

    /// Stops manual Keep-Awake.
    public func stopManual() {
        engine.stopManual()
        reconcile()
    }

    /// Toggles manual Keep-Awake using `defaultDuration` when turning on.
    public func toggleManual(defaultDuration: KeepAwakeDuration = .indefinite) {
        engine.toggleManual(defaultDuration: defaultDuration, at: clock.now)
        reconcile()
    }

    /// Updates the default sleep mode.
    public func setSleepMode(_ mode: SleepMode) {
        engine.setSleepMode(mode)
        reconcile()
    }

    /// Replaces the configured per-app rules.
    public func setAppRules(_ rules: [AppRule]) {
        engine.setAppRules(rules)
        reconcile()
    }

    /// Replaces the set of currently running application instances.
    public func setRunningApps(_ apps: Set<RunningApp>) {
        updateObservedInputs { $0.setRunningApps(apps) }
    }

    /// Records that an application instance launched.
    public func appDidLaunch(_ app: RunningApp) {
        updateObservedInputs { $0.appDidLaunch(app) }
    }

    /// Records that an application instance terminated.
    public func appDidTerminate(_ app: RunningApp) {
        updateObservedInputs { $0.appDidTerminate(app) }
    }

    /// Updates the Battery Guard configuration.
    public func setBatteryGuard(_ config: BatteryGuardConfig) {
        engine.setBatteryGuard(config)
        reconcile()
    }

    /// Updates the latest power source state.
    public func updatePowerState(_ state: PowerState) {
        updateObservedInputs { $0.updatePowerState(state) }
    }

    /// Cancels any pending countdown timer and releases any active power assertion.
    ///
    /// Shutdown is permanent: later events never schedule a timer or acquire an assertion again.
    public func shutdown() {
        guard !isShutDown else {
            return
        }
        isShutDown = true
        timerScheduler.cancel()
        scheduledDeadline = nil
        powerController.deactivate()
        publish(state: .idle, error: nil, notifying: true)
    }

    private func updateObservedInputs(_ update: (inout StayLitEngine) -> Void) {
        let previousPowerState = engine.powerState
        let previousRunningApps = engine.runningApps
        update(&engine)
        reconcile()
        guard !isShutDown,
              engine.powerState != previousPowerState || engine.runningApps != previousRunningApps else {
            return
        }
        onObservedInputsChange?()
    }

    private func handleTimerFired() {
        scheduledDeadline = nil
        reconcile()
    }

    private func reconcile(notifying: Bool = true) {
        guard !isShutDown else {
            return
        }
        let now = clock.now
        engine.expireTimerIfNeeded(at: now)
        let newState = engine.evaluate(at: now)

        reconcileTimer()
        let error = reconcilePowerAssertion(for: newState)
        publish(state: newState, error: error, notifying: notifying)
    }

    private func publish(state: EffectiveState, error: String?, notifying: Bool) {
        guard state != effectiveState || error != lastAssertionError else {
            return
        }
        effectiveState = state
        lastAssertionError = error
        if notifying {
            onStateChange?(state)
        }
    }

    private func reconcileTimer() {
        let desiredDeadline = engine.manualTrigger.expirationDate
        guard desiredDeadline != scheduledDeadline else {
            return
        }

        if let deadline = desiredDeadline {
            scheduledDeadline = deadline
            timerScheduler.schedule(at: deadline) { [weak self] in
                self?.handleTimerFired()
            }
        } else {
            scheduledDeadline = nil
            timerScheduler.cancel()
        }
    }

    /// Brings the held assertion in line with `state`.
    ///
    /// - Returns: A description of the activation error, or `nil` if the desired assertion state is in place.
    private func reconcilePowerAssertion(for state: EffectiveState) -> String? {
        guard state.desiredAssertionMode != powerController.activeMode else {
            return nil
        }
        guard case .active(let mode, let triggers) = state else {
            powerController.deactivate()
            return nil
        }
        do {
            try powerController.activate(mode: mode, reason: engine.assertionReason(for: triggers))
            return nil
        } catch {
            return error.localizedDescription
        }
    }
}
