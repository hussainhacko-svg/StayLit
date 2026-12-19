import Foundation
import IOKit.ps
import Testing
@testable import StayLitCore

@Suite("PowerSourceParser")
struct PowerSourceParserTests {
    @Test("Desktop Mac with no internal battery defaults to AC power with nil percentage")
    func desktopMacWithoutBattery() {
        #expect(PowerSourceParser.parse(descriptions: []) == .acPower)
        let ups: [String: Any] = [
            kIOPSTypeKey as String: kIOPSUPSType,
            kIOPSPowerSourceStateKey as String: kIOPSBatteryPowerValue,
            kIOPSCurrentCapacityKey as String: 40,
            kIOPSMaxCapacityKey as String: 100
        ]
        #expect(PowerSourceParser.parse(descriptions: [ups]) == .acPower)
    }

    @Test("Parses MacBook AC power and battery power states with rounded percentage")
    func parsesACAndBatteryStates() {
        let onAC: [String: Any] = [
            kIOPSTypeKey as String: kIOPSInternalBatteryType,
            kIOPSPowerSourceStateKey as String: kIOPSACPowerValue,
            kIOPSCurrentCapacityKey as String: 84,
            kIOPSMaxCapacityKey as String: 100
        ]
        #expect(PowerSourceParser.parse(descriptions: [onAC]) == PowerState(isOnACPower: true, batteryPercentage: 84))

        let onBattery: [String: Any] = [
            kIOPSTypeKey as String: kIOPSInternalBatteryType,
            kIOPSPowerSourceStateKey as String: kIOPSBatteryPowerValue,
            kIOPSCurrentCapacityKey as String: 1,
            kIOPSMaxCapacityKey as String: 3
        ]
        #expect(PowerSourceParser.parse(descriptions: [onBattery]) == PowerState(isOnACPower: false, batteryPercentage: 33))
    }

    @Test("Clamps out-of-range battery percentages and handles missing capacity keys")
    func clampsAndHandlesMissingCapacity() {
        let over100: [String: Any] = [
            kIOPSTypeKey as String: kIOPSInternalBatteryType,
            kIOPSPowerSourceStateKey as String: kIOPSACPowerValue,
            kIOPSCurrentCapacityKey as String: 120,
            kIOPSMaxCapacityKey as String: 100
        ]
        #expect(PowerSourceParser.parse(descriptions: [over100]).batteryPercentage == 100)

        let negative: [String: Any] = [
            kIOPSTypeKey as String: kIOPSInternalBatteryType,
            kIOPSPowerSourceStateKey as String: kIOPSBatteryPowerValue,
            kIOPSCurrentCapacityKey as String: -5,
            kIOPSMaxCapacityKey as String: 100
        ]
        #expect(PowerSourceParser.parse(descriptions: [negative]).batteryPercentage == 0)

        let missingCapacity: [String: Any] = [
            kIOPSTypeKey as String: kIOPSInternalBatteryType,
            kIOPSPowerSourceStateKey as String: kIOPSBatteryPowerValue
        ]
        #expect(PowerSourceParser.parse(descriptions: [missingCapacity]) == PowerState(isOnACPower: false, batteryPercentage: nil))
    }

    @Test("Uses fallback providing source when battery dictionary omits power source state")
    func usesFallbackProvidingSource() {
        let battery: [String: Any] = [
            kIOPSTypeKey as String: kIOPSInternalBatteryType,
            kIOPSCurrentCapacityKey as String: 55,
            kIOPSMaxCapacityKey as String: 100
        ]
        let state = PowerSourceParser.parse(
            descriptions: [battery],
            fallbackProvidingSource: kIOPSBatteryPowerValue
        )
        #expect(state == PowerState(isOnACPower: false, batteryPercentage: 55))
    }
}
