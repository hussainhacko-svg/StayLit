import AppKit
import StayLitCore
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    let appModel: AppModel

    var body: some View {
        TabView {
            GeneralSettingsTab(appModel: appModel)
                .tabItem {
                    Label("General", systemImage: "gearshape")
                }

            AppRulesSettingsTab(appModel: appModel)
                .tabItem {
                    Label("App Rules", systemImage: "app.badge.checkmark")
                }

            BatteryGuardSettingsTab(appModel: appModel)
                .tabItem {
                    Label("Battery Guard", systemImage: "battery.50")
                }
        }
        .padding(16)
        .frame(width: 480, height: 380)
    }
}

private struct GeneralSettingsTab: View {
    let appModel: AppModel

    var body: some View {
        Form {
            Section("Default Sleep Mode") {
                Picker(
                    "When StayLit is active:",
                    selection: Binding(
                        get: { appModel.sleepMode },
                        set: { appModel.setSleepMode($0) }
                    )
                ) {
                    Text("Display + System").tag(SleepMode.displayAndSystem)
                    Text("System Only (allow display sleep)").tag(SleepMode.systemOnly)
                }
                .pickerStyle(.radioGroup)

                Text(sleepModeCaption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Startup") {
                switch appModel.launchAtLoginState {
                case .enabled:
                    Toggle("Launch StayLit at Login", isOn: launchAtLoginBinding(current: true))
                case .disabled:
                    Toggle("Launch StayLit at Login", isOn: launchAtLoginBinding(current: false))
                case .requiresApproval:
                    Text("Approval needed in System Settings to launch at login.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack {
                        Button("Cancel Request") {
                            appModel.setLaunchAtLogin(false)
                        }
                        Spacer()
                        Button("Open Login Items…") {
                            appModel.launchAtLogin.openSystemSettingsLoginItems()
                        }
                    }
                case .unavailable(let reason):
                    Toggle("Launch StayLit at Login", isOn: .constant(false))
                        .disabled(true)
                    Text(reason)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if let error = appModel.launchAtLoginError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            Section("Safety") {
                Text("StayLit uses public IOKit power assertions with zero privacy permissions. Closing your Mac's lid continues to trigger normal clamshell sleep for thermal safety.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
    }

    private var sleepModeCaption: String {
        switch appModel.sleepMode {
        case .displayAndSystem:
            return "Prevents both the display and the Mac from sleeping while active."
        case .systemOnly:
            return "Keeps background tasks running while allowing the display to dim and sleep."
        }
    }

    private func launchAtLoginBinding(current: Bool) -> Binding<Bool> {
        Binding(
            get: { current },
            set: { appModel.setLaunchAtLogin($0) }
        )
    }
}

private struct AppRulesSettingsTab: View {
    let appModel: AppModel

    private var runningBundleIdentifiers: Set<String> {
        Set(appModel.runningApps.map(\.bundleIdentifier))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Keep your Mac awake automatically whenever any enabled app below is running.")
                .font(.caption)
                .foregroundStyle(.secondary)

            if appModel.appRules.isEmpty {
                ContentUnavailableView(
                    "No App Rules",
                    systemImage: "app.badge.checkmark",
                    description: Text("Choose an application or add a currently running app to keep your Mac awake automatically.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(appModel.appRules) { rule in
                        AppRuleRow(
                            rule: rule,
                            isRunning: runningBundleIdentifiers.contains(rule.bundleIdentifier),
                            onUpdate: { appModel.updateAppRule($0) },
                            onDelete: { appModel.removeAppRule(bundleIdentifier: rule.bundleIdentifier) }
                        )
                    }
                }
                .listStyle(.bordered)
            }

            HStack {
                Button("Choose App…") {
                    chooseAppFromPanel()
                }

                Menu("Add Running App") {
                    let candidates = runningAppCandidates()
                    if candidates.isEmpty {
                        Text("No other running apps available")
                    } else {
                        ForEach(candidates, id: \.bundleIdentifier) { candidate in
                            Button(candidate.displayName) {
                                appModel.addAppRule(
                                    AppRule(
                                        bundleIdentifier: candidate.bundleIdentifier,
                                        displayName: candidate.displayName
                                    )
                                )
                            }
                        }
                    }
                }
                .fixedSize()

                Spacer()
            }
        }
        .padding(.top, 4)
    }

    private func chooseAppFromPanel() {
        let panel = NSOpenPanel()
        panel.title = "Choose Application"
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true

        guard panel.runModal() == .OK,
              let url = panel.url,
              let bundle = Bundle(url: url),
              let bundleID = bundle.bundleIdentifier,
              !bundleID.isEmpty else {
            return
        }
        guard bundleID != Bundle.main.bundleIdentifier else {
            let alert = NSAlert()
            alert.messageText = "StayLit can’t watch itself"
            alert.informativeText = "A rule for StayLit would keep your Mac awake whenever StayLit is running."
            alert.runModal()
            return
        }

        let displayName = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? FileManager.default.displayName(atPath: url.path)

        appModel.addAppRule(AppRule(bundleIdentifier: bundleID, displayName: displayName))
    }

    private func runningAppCandidates() -> [(bundleIdentifier: String, displayName: String)] {
        let existingIDs = Set(appModel.appRules.map(\.bundleIdentifier))
        let selfBundleID = Bundle.main.bundleIdentifier
        var seen: Set<String> = []
        var candidates: [(bundleIdentifier: String, displayName: String)] = []

        for app in NSWorkspace.shared.runningApplications {
            guard let bundleID = app.bundleIdentifier,
                  !bundleID.isEmpty,
                  bundleID != selfBundleID,
                  !existingIDs.contains(bundleID),
                  seen.insert(bundleID).inserted else {
                continue
            }
            let name = app.localizedName ?? bundleID
            candidates.append((bundleIdentifier: bundleID, displayName: name))
        }

        return candidates.sorted { lhs, rhs in
            let cmp = lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName)
            if cmp != .orderedSame {
                return cmp == .orderedAscending
            }
            return lhs.bundleIdentifier < rhs.bundleIdentifier
        }
    }
}

private struct AppRuleRow: View {
    let rule: AppRule
    let isRunning: Bool
    let onUpdate: (AppRule) -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            appIcon
                .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text(rule.displayName)
                        .font(.system(size: 12.5, weight: .medium))
                        .lineLimit(1)
                    if isRunning {
                        Text("Running")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(.green)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.green.opacity(0.14), in: Capsule())
                    }
                }
                Text(rule.bundleIdentifier)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 6)

            Picker(
                "Sleep Mode",
                selection: Binding(
                    get: { rule.sleepModeOverride },
                    set: { newOverride in
                        var updated = rule
                        updated.sleepModeOverride = newOverride
                        onUpdate(updated)
                    }
                )
            ) {
                Text("Default").tag(SleepMode?.none)
                Text("Display + System").tag(SleepMode?.some(.displayAndSystem))
                Text("System Only").tag(SleepMode?.some(.systemOnly))
            }
            .labelsHidden()
            .controlSize(.small)
            .frame(width: 126)

            Toggle(
                "Enabled",
                isOn: Binding(
                    get: { rule.isEnabled },
                    set: { isEnabled in
                        var updated = rule
                        updated.isEnabled = isEnabled
                        onUpdate(updated)
                    }
                )
            )
            .toggleStyle(.switch)
            .labelsHidden()
            .controlSize(.small)

            Button(role: .destructive, action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 11.5))
            }
            .buttonStyle(.borderless)
            .help("Remove rule")
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private var appIcon: some View {
        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: rule.bundleIdentifier) {
            let icon = NSWorkspace.shared.icon(forFile: appURL.path)
            Image(nsImage: icon)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
        } else {
            Image(systemName: "app")
                .font(.system(size: 16))
                .foregroundStyle(.secondary)
        }
    }
}

private struct BatteryGuardSettingsTab: View {
    let appModel: AppModel

    private var config: BatteryGuardConfig { appModel.batteryGuard }

    var body: some View {
        Form {
            Section("Safety Brake") {
                Toggle(
                    "Enable Battery Guard",
                    isOn: Binding(
                        get: { config.isEnabled },
                        set: { isEnabled in
                            var updated = config
                            updated.isEnabled = isEnabled
                            appModel.setBatteryGuard(updated)
                        }
                    )
                )

                Toggle(
                    "Pause whenever on battery power (AC only)",
                    isOn: Binding(
                        get: { config.pauseOnBatteryPower },
                        set: { pauseOnBattery in
                            var updated = config
                            updated.pauseOnBatteryPower = pauseOnBattery
                            appModel.setBatteryGuard(updated)
                        }
                    )
                )
                .disabled(!config.isEnabled)

                VStack(alignment: .leading, spacing: 6) {
                    Toggle(
                        "Pause at or below battery level",
                        isOn: Binding(
                            get: { config.minimumBatteryPercentage != nil },
                            set: { useThreshold in
                                var updated = config
                                updated.minimumBatteryPercentage = useThreshold ? appModel.lastBatteryThreshold : nil
                                appModel.setBatteryGuard(updated)
                            }
                        )
                    )

                    if let threshold = config.minimumBatteryPercentage {
                        HStack(spacing: 10) {
                            Slider(
                                value: Binding(
                                    get: { Double(threshold) },
                                    set: { newValue in
                                        var updated = config
                                        updated.minimumBatteryPercentage = Int((newValue / 5).rounded()) * 5
                                        appModel.setBatteryGuard(updated)
                                    }
                                ),
                                in: 5...95,
                                step: 5
                            )

                            Stepper(
                                "≤ \(threshold)%",
                                value: Binding(
                                    get: { threshold },
                                    set: { newValue in
                                        var updated = config
                                        updated.minimumBatteryPercentage = min(95, max(5, newValue))
                                        appModel.setBatteryGuard(updated)
                                    }
                                ),
                                in: 5...95,
                                step: 5
                            )
                            .monospacedDigit()
                            .fixedSize()
                        }
                    }
                }
                .disabled(!config.isEnabled || config.pauseOnBatteryPower)
            }

            Section("Current Power Status") {
                HStack {
                    Text("Power source")
                    Spacer()
                    Text(powerSourceLabel)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
        }
        .formStyle(.grouped)
    }

    private var powerSourceLabel: String {
        if appModel.powerState.isOnACPower {
            if let pct = appModel.powerState.batteryPercentage {
                return "AC Power (\(pct)%)"
            }
            return "AC Power"
        }
        if let pct = appModel.powerState.batteryPercentage {
            return "Battery (\(pct)%)"
        }
        return "Battery"
    }
}
