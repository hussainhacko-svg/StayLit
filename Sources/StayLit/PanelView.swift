import StayLitCore
import SwiftUI

struct PanelView: View {
    let appModel: AppModel
    let countdownClock: PanelCountdownClock
    let onOpenSettings: () -> Void
    let onQuit: () -> Void

    private static let panelWidth: CGFloat = 304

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

            Rectangle()
                .fill(Color.primary.opacity(0.12))
                .frame(height: 0.5)

            footerRow
        }
        .padding(14)
        .frame(width: Self.panelWidth)
    }

    private var statusHeader: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: statusSymbolName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(statusTintColor)
                .frame(width: 28, height: 28)
                .background(statusTintColor.opacity(0.14), in: Circle())

            VStack(alignment: .leading, spacing: 1) {
                Text(statusTitle)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(statusSubtitle)
                    .font(.system(size: 11))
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
            .controlSize(.small)
        }
    }

    private func errorBanner(message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 12))
                .foregroundStyle(.red)
                .padding(.top, 1)

            Text(message)
                .font(.system(size: 11))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 4)

            Button("Retry") {
                appModel.retryAssertion()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.primary.opacity(0.1), in: Capsule())
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.red.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func batteryGuardBanner(reason: BatteryGuardPauseReason, suppressed: ActiveTriggers) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Image(systemName: "pause.circle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.orange)
                Text(batteryGuardReasonText(reason))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.primary)
            }

            if let suppressedSummary = triggerSummary(for: suppressed) {
                Text("Suppressed: \(suppressedSummary)")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 18)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var quickTimersSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Quick Timer")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)

                Spacer()

                if let remaining = appModel.remainingManualTime(at: countdownClock.now) {
                    Text(CountdownFormatter.formatRemaining(remaining))
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.primary)

                    Button("Cancel") {
                        appModel.stopManual()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .medium))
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
                            .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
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
    }

    private var sleepModeSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Sleep Mode")
                .font(.system(size: 11, weight: .medium))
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
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func sleepModeButton(mode: SleepMode, title: String, symbol: String) -> some View {
        let isSelected = appModel.sleepMode == mode
        return Button {
            appModel.setSleepMode(mode)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .medium))
                Text(title)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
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
        let names = apps.map(\.displayName).joined(separator: ", ")
        return HStack(spacing: 6) {
            Image(systemName: "app.badge.checkmark")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Text("Active app rules: \(names)")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var footerRow: some View {
        HStack {
            Button(action: onOpenSettings) {
                HStack(spacing: 4) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 11.5))
                    Text("Settings…")
                        .font(.system(size: 11.5))
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(.primary)

            Spacer()

            if !appModel.powerState.isOnACPower, let pct = appModel.powerState.batteryPercentage {
                Label("\(pct)%", systemImage: "battery.50")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .padding(.trailing, 8)
            }

            Button("Quit", action: onQuit)
                .buttonStyle(.plain)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        }
    }

    private var activeMatchingApps: [AppRule] {
        // While paused, the Battery Guard banner already lists the suppressed apps.
        guard case .active(_, let triggers) = appModel.effectiveState else {
            return []
        }
        return triggers.matchingApps
    }

    private var statusSymbolName: String {
        switch appModel.visualState {
        case .idle:
            return "sun.max"
        case .active(.displayAndSystem):
            return "sun.max.fill"
        case .active(.systemOnly):
            return "sun.horizon.fill"
        case .pausedByBatteryGuard:
            return "pause.circle"
        case .error:
            return "exclamationmark.triangle.fill"
        }
    }

    private var statusTintColor: Color {
        switch appModel.visualState {
        case .idle:
            return .secondary
        case .active:
            return .accentColor
        case .pausedByBatteryGuard:
            return .orange
        case .error:
            return .red
        }
    }

    private var statusTitle: String {
        switch appModel.visualState {
        case .idle:
            return "StayLit is Off"
        case .active:
            return "Staying Awake"
        case .pausedByBatteryGuard:
            return "Paused by Battery Guard"
        case .error:
            return "Assertion Error"
        }
    }

    private var statusSubtitle: String {
        switch appModel.visualState {
        case .idle:
            return "Mac will sleep normally"
        case .active(.displayAndSystem):
            return "Keeping display & system awake"
        case .active(.systemOnly):
            return "System awake, display may sleep"
        case .pausedByBatteryGuard:
            return "Waiting for power recovery"
        case .error:
            return "No power assertion held"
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
