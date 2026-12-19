import AppKit
import StayLitCore

@MainActor
final class StatusController: NSObject {
    private let statusItem: NSStatusItem
    private let appModel: AppModel
    private let panelController: GlassPanelController

    init(appModel: AppModel, panelController: GlassPanelController) {
        self.appModel = appModel
        self.panelController = panelController
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(handleStatusButtonClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.imagePosition = .imageOnly
        }
    }

    func update(visualState: MenuBarVisualState, effectiveState: EffectiveState) {
        guard let button = statusItem.button else {
            return
        }

        let symbolConfig = NSImage.SymbolConfiguration(pointSize: 15, weight: .medium)
        let image = NSImage(
            systemSymbolName: symbolName(for: visualState),
            accessibilityDescription: toolTip(for: visualState)
        )?.withSymbolConfiguration(symbolConfig)
        image?.isTemplate = true
        button.image = image
        button.toolTip = toolTip(for: visualState)

        panelController.syncCountdownTicker()
    }

    @objc
    private func handleStatusButtonClick(_ sender: NSStatusBarButton) {
        if let event = NSApp.currentEvent {
            let isRightClick = event.type == .rightMouseUp || event.type == .rightMouseDown
            let isOptionClick = event.modifierFlags.contains(.option)
            if isRightClick || isOptionClick {
                appModel.toggleManual(defaultDuration: .indefinite)
                return
            }
        }
        panelController.toggle(relativeTo: sender)
    }

    private func symbolName(for visualState: MenuBarVisualState) -> String {
        switch visualState {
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

    private func toolTip(for visualState: MenuBarVisualState) -> String {
        switch visualState {
        case .idle:
            return "StayLit: Idle"
        case .active(.displayAndSystem):
            return "StayLit: Keeping Display & System Awake"
        case .active(.systemOnly):
            return "StayLit: Keeping System Awake (Display May Sleep)"
        case .pausedByBatteryGuard:
            return "StayLit: Paused by Battery Guard"
        case .error(let message):
            return "StayLit: Assertion Error — \(message)"
        }
    }
}
