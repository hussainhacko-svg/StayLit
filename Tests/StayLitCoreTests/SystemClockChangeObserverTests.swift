import Foundation
import Testing
@testable import StayLitCore

@MainActor
@Suite("SystemClockChangeObserver")
struct SystemClockChangeObserverTests {
    @Test("Delivers clock change events until stopped")
    func deliversUntilStopped() {
        let center = NotificationCenter()
        let observer = SystemClockChangeObserver(notificationCenter: center)
        var changes = 0
        observer.startObserving { changes += 1 }
        center.post(name: .NSSystemClockDidChange, object: nil)
        #expect(changes == 1)

        observer.stopObserving()
        center.post(name: .NSSystemClockDidChange, object: nil)
        #expect(changes == 1)
    }

    @Test("Discarding the observer without stopping removes its registration")
    func discardingRemovesRegistration() {
        let center = NotificationCenter()
        var changes = 0
        do {
            let observer = SystemClockChangeObserver(notificationCenter: center)
            observer.startObserving { changes += 1 }
        }
        center.post(name: .NSSystemClockDidChange, object: nil)
        #expect(changes == 0)
    }
}
