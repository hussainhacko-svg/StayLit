import Foundation
import IOKit.ps

/// Parses raw IOKit power source description dictionaries into a `PowerState`.
public enum PowerSourceParser {
    /// Parses power source descriptions into a `PowerState`.
    ///
    /// If no internal battery is present (for example, on a desktop Mac), returns `.acPower`.
    public static func parse(
        descriptions: [[String: Any]],
        fallbackProvidingSource: String? = nil
    ) -> PowerState {
        guard let battery = descriptions.first(where: {
            ($0[kIOPSTypeKey as String] as? String) == kIOPSInternalBatteryType
        }) else {
            return .acPower
        }

        let sourceState = (battery[kIOPSPowerSourceStateKey as String] as? String) ?? fallbackProvidingSource
        let isOnACPower: Bool
        switch sourceState {
        case kIOPSBatteryPowerValue:
            isOnACPower = false
        case kIOPSACPowerValue:
            isOnACPower = true
        default:
            isOnACPower = true
        }

        let batteryPercentage = percentage(from: battery)
        return PowerState(isOnACPower: isOnACPower, batteryPercentage: batteryPercentage)
    }

    private static func percentage(from description: [String: Any]) -> Int? {
        guard let current = intValue(description[kIOPSCurrentCapacityKey as String]),
              let maxCapacity = intValue(description[kIOPSMaxCapacityKey as String]),
              maxCapacity > 0 else {
            return nil
        }
        let raw = (Double(current) / Double(maxCapacity) * 100.0).rounded()
        return min(100, max(0, Int(raw)))
    }

    private static func intValue(_ raw: Any?) -> Int? {
        if let int = raw as? Int {
            return int
        }
        if let number = raw as? NSNumber {
            return number.intValue
        }
        return nil
    }
}
