import AppKit
import Testing
@testable import StayLitCore

@MainActor
@Suite("SystemWakeObserver")
struct SystemWakeObserverTests {
    @Test("Delivers wake events until stopped")
    func deliversUntilStopped() {
        let center = NotificationCenter()
        let observer = SystemWakeObserver(notificationCenter: center)
        var wakes = 0
        observer.startObserving { wakes += 1 }
        center.post(name: NSWorkspace.didWakeNotification, object: nil)
        #expect(wakes == 1)

        observer.stopObserving()
        center.post(name: NSWorkspace.didWakeNotification, object: nil)
        #expect(wakes == 1)
    }

    @Test("Discarding the observer without stopping removes its registration")
    func discardingRemovesRegistration() {
        let center = NotificationCenter()
        var wakes = 0
        do {
            let observer = SystemWakeObserver(notificationCenter: center)
            observer.startObserving { wakes += 1 }
        }
        center.post(name: NSWorkspace.didWakeNotification, object: nil)
        #expect(wakes == 0)
    }
}
