import Foundation
import IOKit.pwr_mgt
import Testing
@testable import StayLitCore

@MainActor
@Suite("PowerAssertionController")
struct PowerAssertionControllerTests {
    @Test("Maps displayAndSystem and systemOnly to the public IOKit assertion types")
    func mapsSleepModesToIOKitTypes() throws {
        let backend = FakeIOPMAssertionBackend()
        let controller = PowerAssertionController(backend: backend)

        try controller.activate(mode: .displayAndSystem, reason: "StayLit: Manual")
        #expect(controller.activeMode == .displayAndSystem)

        try controller.activate(mode: .systemOnly, reason: "StayLit: System")
        #expect(controller.activeMode == .systemOnly)

        #expect(backend.events == [
            .create(type: kIOPMAssertionTypeNoDisplaySleep, reason: "StayLit: Manual", id: 1),
            .release(id: 1),
            .create(type: kIOPMAssertionTypeNoIdleSleep, reason: "StayLit: System", id: 2)
        ])
    }

    @Test("Failed switch releases old assertion before creating new and leaves activeMode nil")
    func failedSwitchReleasesOldAndLeavesNothingHeld() throws {
        let backend = FakeIOPMAssertionBackend()
        let controller = PowerAssertionController(backend: backend)

        try controller.activate(mode: .displayAndSystem, reason: "StayLit: First")
        #expect(controller.activeMode == .displayAndSystem)

        backend.errorToThrow = .createFailed(code: -536870212)
        #expect(throws: PowerAssertionError.createFailed(code: -536870212)) {
            try controller.activate(mode: .systemOnly, reason: "StayLit: Second")
        }

        #expect(controller.activeMode == nil)
        #expect(backend.events == [
            .create(type: kIOPMAssertionTypeNoDisplaySleep, reason: "StayLit: First", id: 1),
            .release(id: 1),
            .create(type: kIOPMAssertionTypeNoIdleSleep, reason: "StayLit: Second", id: 2)
        ])
    }

    @Test("Deactivate releases once and is idempotent")
    func deactivateIsIdempotent() throws {
        let backend = FakeIOPMAssertionBackend()
        let controller = PowerAssertionController(backend: backend)

        controller.deactivate()
        #expect(backend.events.isEmpty)

        try controller.activate(mode: .displayAndSystem, reason: "StayLit: Test")
        controller.deactivate()
        controller.deactivate()

        #expect(controller.activeMode == nil)
        #expect(backend.events == [
            .create(type: kIOPMAssertionTypeNoDisplaySleep, reason: "StayLit: Test", id: 1),
            .release(id: 1)
        ])
    }

    @Test("Deinit releases a still-held assertion automatically")
    func deinitReleasesAssertion() throws {
        let backend = FakeIOPMAssertionBackend()
        do {
            let controller = PowerAssertionController(backend: backend)
            try controller.activate(mode: .systemOnly, reason: "StayLit: Scoped")
            #expect(controller.activeMode == .systemOnly)
        }

        #expect(backend.events == [
            .create(type: kIOPMAssertionTypeNoIdleSleep, reason: "StayLit: Scoped", id: 1),
            .release(id: 1)
        ])
    }
}
