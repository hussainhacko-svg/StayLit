import StayLitCore
import SwiftUI

struct PanelView: View {
    let appModel: AppModel
    let countdownClock: PanelCountdownClock
    let onOpenSettings: () -> Void
    let onQuit: () -> Void

    private static let panelWidth: CGFloat = 320

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            statusHeader

            if let errorMessage = appModel.lastAssertionError {
                errorBanner(message: errorMessage)
            }

            if case .pausedByBatteryGuard(let reason, let suppressed) = appModel.effectiveState {
                batteryGuardBanner(reason: reason, suppressed: suppressed)
            }

            quickTimersSection

            sleepModeSection

            if !activeMatchingApps.isEmpty {
                activeAppRulesRow(apps: activeMatchingApps)
            }

            Button(action: onOpenSettings) {
                Text("Settings…")
                    .frame(maxWidth: .infinity)
            }
            .controlSize(.large)
            .panelGlassButton()

            Divider()

            footerRow
        }
        .padding(14)
        .frame(width: Self.panelWidth)
    }

    private var statusHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("StayLit")
                    .font(.headline)
                Text(statusLine)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Toggle(
                "Keep Awake",
                isOn: Binding(
                    get: { appModel.manualTrigger.isActive },
                    set: { isOn in
                        if isOn {
                            appModel.startManual(duration: .indefinite)
                        } else {
                            appModel.stopManual()
                        }
                    }
                )
            )
            .toggleStyle(.switch)
            .labelsHidden()
        }
    }

    private func errorBanner(message: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(.red)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 4)

            Button("Retry") {
                appModel.retryAssertion()
            }
            .controlSize(.small)
            .panelGlassButton()
        }
        .panelCard()
    }

    private func batteryGuardBanner(reason: BatteryGuardPauseReason, suppressed: ActiveTriggers) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(batteryGuardReasonText(reason), systemImage: "pause.circle.fill")
                .font(.callout.weight(.semibold))
                .foregroundStyle(.orange)

            if let suppressedSummary = triggerSummary(for: suppressed) {
                Text("Suppressed: \(suppressedSummary)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .panelCard()
    }

    private var quickTimersSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Quick Timer")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                if let remaining = appModel.remainingManualTime(at: countdownClock.now) {
                    Text(CountdownFormatter.formatRemaining(remaining))
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.primary)

                    Button("Cancel") {
                        appModel.stopManual()
                    }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 4)
                }
            }

            HStack(spacing: 6) {
                ForEach(KeepAwakeDuration.quickPresets, id: \.self) { preset in
                    let isSelected = appModel.activeManualDuration == preset
                    Button {
                        appModel.startManual(duration: preset)
                    } label: {
                        Text(CountdownFormatter.presetLabel(for: preset))
                            .font(.callout.weight(isSelected ? .semibold : .regular))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(
                                isSelected
                                    ? Color.accentColor.opacity(0.24)
                                    : Color.primary.opacity(0.08),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                            .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .panelCard()
    }

    private var sleepModeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Sleep Mode")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 6) {
                sleepModeButton(
                    mode: .displayAndSystem,
                    title: "Display + System",
                    symbol: "sun.max.fill"
                )
                sleepModeButton(
                    mode: .systemOnly,
                    title: "System Only",
                    symbol: "sun.horizon.fill"
                )
            }

            if let overrideNote = AppRuleOverrideNote.text(for: appModel.effectiveState, defaultMode: appModel.sleepMode) {
                Text(overrideNote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .panelCard()
    }

    private func sleepModeButton(mode: SleepMode, title: String, symbol: String) -> some View {
        let isSelected = appModel.sleepMode == mode
        return Button {
            appModel.setSleepMode(mode)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.caption)
                Text(title)
                    .font(.callout.weight(isSelected ? .semibold : .regular))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(
                isSelected
                    ? Color.accentColor.opacity(0.24)
                    : Color.primary.opacity(0.08),
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
        }
        .buttonStyle(.plain)
    }

    private func activeAppRulesRow(apps: [AppRule]) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(apps.map(\.displayName).joined(separator: ", "))
                .font(.callout.weight(.semibold))
                .lineLimit(1)
                .truncationMode(.tail)
            Text(apps.count == 1 ? "App rule active" : "App rules active")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .panelCard()
    }

    private var footerRow: some View {
        HStack(spacing: 8) {
            Text(appRulesSummary)

            if !appModel.powerState.isOnACPower, let pct = appModel.powerState.batteryPercentage {
                Label("\(pct)%", systemImage: batterySymbolName(for: pct))
                    .monospacedDigit()
            }

            Spacer()

            Button("Quit", action: onQuit)
                .buttonStyle(.plain)
                .keyboardShortcut("q")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private var appRulesSummary: String {
        let count = appModel.appRules.filter(\.isEnabled).count
        switch count {
        case 0:
            return "No app rules"
        case 1:
            return "1 app rule"
        default:
            return "\(count) app rules"
        }
    }

    private var activeMatchingApps: [AppRule] {
        // While paused, the Battery Guard banner already lists the suppressed apps.
        guard case .active(_, let triggers) = appModel.effectiveState else {
            return []
        }
        return triggers.matchingApps
    }

    private func batterySymbolName(for percentage: Int) -> String {
        switch percentage {
        case ...12:
            return "battery.0percent"
        case ...37:
            return "battery.25percent"
        case ...62:
            return "battery.50percent"
        case ...87:
            return "battery.75percent"
        default:
            return "battery.100percent"
        }
    }

    private var statusLine: String {
        switch appModel.visualState {
        case .idle:
            return "Off · Mac sleeps normally"
        case .active(.displayAndSystem):
            return "Keeping display & system awake"
        case .active(.systemOnly):
            return "System awake, display may sleep"
        case .pausedByBatteryGuard:
            return "Paused by Battery Guard"
        case .error:
            return "Error · not keeping awake"
        }
    }

    private func batteryGuardReasonText(_ reason: BatteryGuardPauseReason) -> String {
        switch reason {
        case .onBatteryPower:
            return "Paused on battery power (AC only)"
        case .lowBattery(let current, let threshold):
            return "Battery at \(current)% (threshold \(threshold)%)"
        }
    }

    private func triggerSummary(for triggers: ActiveTriggers) -> String? {
        var parts: [String] = []
        switch triggers.manual {
        case .off:
            break
        case .indefinite:
            parts.append("Manual")
        case .timed:
            parts.append("Timer")
        }
        parts.append(contentsOf: triggers.matchingApps.map(\.displayName))
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }
}
