import Foundation

/// Snapshot of the Mac's power source state.
public struct PowerState: Sendable, Equatable, Hashable {
    /// Whether the Mac is currently connected to external AC power.
    public let isOnACPower: Bool

    /// Current battery percentage (`0...100`), or `nil` when no battery is present (e.g., desktop Macs).
    public let batteryPercentage: Int?

    /// Convenience state representing external AC power with no battery reading.
    public static let acPower = PowerState(isOnACPower: true, batteryPercentage: nil)

    /// Creates a power state snapshot.
    public init(isOnACPower: Bool, batteryPercentage: Int?) {
        self.isOnACPower = isOnACPower
        self.batteryPercentage = batteryPercentage
    }
}
