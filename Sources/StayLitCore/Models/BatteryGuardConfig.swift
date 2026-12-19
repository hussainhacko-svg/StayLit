import Foundation

/// Configuration for the Battery Guard safety brake.
public struct BatteryGuardConfig: Sendable, Equatable, Hashable, Codable {
    /// Whether Battery Guard is enabled.
    public var isEnabled: Bool

    /// When `true`, pauses Keep-Awake immediately whenever running on battery power.
    public var pauseOnBatteryPower: Bool

    /// Optional battery percentage threshold (`0...100`) at or below which Keep-Awake pauses while unplugged.
    ///
    /// Values outside `0...100` are clamped, including on assignment and decoding.
    public var minimumBatteryPercentage: Int? {
        didSet { minimumBatteryPercentage = Self.clamped(minimumBatteryPercentage) }
    }

    /// Creates a Battery Guard configuration, clamping `minimumBatteryPercentage` to `0...100` when provided.
    public init(
        isEnabled: Bool = true,
        pauseOnBatteryPower: Bool = false,
        minimumBatteryPercentage: Int? = 20
    ) {
        self.isEnabled = isEnabled
        self.pauseOnBatteryPower = pauseOnBatteryPower
        self.minimumBatteryPercentage = Self.clamped(minimumBatteryPercentage)
    }

    /// Decodes a Battery Guard configuration, clamping `minimumBatteryPercentage` to `0...100`.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            isEnabled: try container.decode(Bool.self, forKey: .isEnabled),
            pauseOnBatteryPower: try container.decode(Bool.self, forKey: .pauseOnBatteryPower),
            minimumBatteryPercentage: try container.decodeIfPresent(Int.self, forKey: .minimumBatteryPercentage)
        )
    }

    private static func clamped(_ percentage: Int?) -> Int? {
        percentage.map { min(100, max(0, $0)) }
    }
}
