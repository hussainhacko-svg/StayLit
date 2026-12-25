import Foundation
import IOKit.ps
import os

private struct SendableRunLoopSource: @unchecked Sendable {
    // CFRunLoopSource removal and invalidation are thread-safe CoreFoundation operations,
    // and the source is only ever touched here to remove/invalidate it on stop or deinit.
    let source: CFRunLoopSource
}

private func iopsPowerSourceCallback(_ context: UnsafeMutableRawPointer?) {
    guard let context else {
        return
    }
    let observer = Unmanaged<SystemPowerSourceObserver>.fromOpaque(context).takeUnretainedValue()
    MainActor.assumeIsolated {
        observer.handlePowerSourceChanged()
    }
}

/// Reads and observes Mac power source changes via public `IOKit.ps` APIs.
@MainActor
public final class SystemPowerSourceObserver: PowerSourceObserving {
    private let runLoopSource = OSAllocatedUnfairLock<SendableRunLoopSource?>(initialState: nil)
    private var onChange: (@MainActor (PowerState?) -> Void)?

    /// Creates a power source observer backed by `IOPSNotificationCreateRunLoopSource`.
    public init() {}

    deinit {
        if let wrapped = runLoopSource.withLock({ state -> SendableRunLoopSource? in
            let current = state
            state = nil
            return current
        }) {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), wrapped.source, .commonModes)
            CFRunLoopSourceInvalidate(wrapped.source)
        }
    }

    /// Reads the current power source state from `IOPSCopyPowerSourcesInfo`, or returns `nil` if the read fails.
    public func currentPowerState() -> PowerState? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else {
            return nil
        }
        // A "Get" function: the caller does not own the returned string, so it must not be released.
        let fallbackProvidingSource = IOPSGetProvidingPowerSourceType(blob)?.takeUnretainedValue() as String?
        guard let sources = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else {
            return nil
        }
        let descriptions: [[String: Any]] = sources.compactMap { source in
            IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue() as? [String: Any]
        }
        // A missing description could hide the battery and look like a desktop Mac on AC power.
        guard descriptions.count == sources.count else {
            return nil
        }
        return PowerSourceParser.parse(
            descriptions: descriptions,
            fallbackProvidingSource: fallbackProvidingSource
        )
    }

    /// Registers an IOPS run-loop callback on the main run loop, replacing any prior registration.
    public func startObserving(onChange: @escaping @MainActor (PowerState?) -> Void) {
        stopObserving()
        self.onChange = onChange

        let context = Unmanaged.passUnretained(self).toOpaque()
        guard let source = IOPSNotificationCreateRunLoopSource(iopsPowerSourceCallback, context)?.takeRetainedValue() else {
            return
        }
        let wrapped = SendableRunLoopSource(source: source)
        runLoopSource.withLock { $0 = wrapped }
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    }

    /// Removes and invalidates the IOPS run-loop source. Safe to call repeatedly.
    public func stopObserving() {
        onChange = nil
        guard let wrapped = runLoopSource.withLock({ state -> SendableRunLoopSource? in
            let current = state
            state = nil
            return current
        }) else {
            return
        }
        CFRunLoopRemoveSource(CFRunLoopGetMain(), wrapped.source, .commonModes)
        CFRunLoopSourceInvalidate(wrapped.source)
    }

    fileprivate func handlePowerSourceChanged() {
        onChange?(currentPowerState())
    }
}
