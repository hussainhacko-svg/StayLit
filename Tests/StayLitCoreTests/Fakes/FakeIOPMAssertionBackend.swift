import Foundation
import os
import StayLitCore

/// Thread-safe fake backend recording IOKit assertion calls without touching macOS power state.
final class FakeIOPMAssertionBackend: IOPMAssertionBackend {
    enum Event: Equatable, Sendable {
        case create(type: String, reason: String, id: UInt32)
        case release(id: UInt32)
    }

    private struct State: Sendable {
        var nextID: UInt32 = 1
        var events: [Event] = []
        var errorToThrow: PowerAssertionError?
    }

    private let state = OSAllocatedUnfairLock<State>(initialState: State())

    var events: [Event] {
        state.withLock { $0.events }
    }

    var errorToThrow: PowerAssertionError? {
        get { state.withLock { $0.errorToThrow } }
        set { state.withLock { $0.errorToThrow = newValue } }
    }

    func createAssertion(type: String, reason: String) throws -> UInt32 {
        try state.withLock { state in
            let id = state.nextID
            state.nextID += 1
            state.events.append(.create(type: type, reason: reason, id: id))
            if let error = state.errorToThrow {
                throw error
            }
            return id
        }
    }

    func releaseAssertion(id: UInt32) {
        state.withLock { state in
            state.events.append(.release(id: id))
        }
    }
}
