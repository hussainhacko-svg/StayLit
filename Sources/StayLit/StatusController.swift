import AppKit
import StayLitCore

@MainActor
final class StatusController: NSObject {
    private let statusItem: NSStatusItem
    private let appModel: AppModel
    private let panelController: GlassPanelController
    private var lastVisualState: MenuBarVisualState?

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

        panelController.onVisibilityChange = { [weak self] _ in
            self?.syncHighlight()
        }
    }

    func update(visualState: MenuBarVisualState, effectiveState: EffectiveState) {
        guard let button = statusItem.button else {
            return
        }

        if visualState != lastVisualState {
            let symbolConfig = NSImage.SymbolConfiguration(pointSize: 15, weight: .medium)
            let description = visualState.toolTip
            let image = NSImage(
                systemSymbolName: visualState.symbolName,
                accessibilityDescription: description
            )?.withSymbolConfiguration(symbolConfig)
            image?.isTemplate = true
            button.image = image
            button.toolTip = description
            lastVisualState = visualState
        }

        panelController.syncCountdownTicker()
    }

    @objc
    private func handleStatusButtonClick(_ sender: NSStatusBarButton) {
        if let event = NSApp.currentEvent {
            let isRightClick = event.type == .rightMouseUp || event.type == .rightMouseDown
            let isOptionClick = event.modifierFlags.contains(.option)
            if isRightClick || isOptionClick {
                appModel.toggleManual(defaultDuration: .indefinite)
                syncHighlight()
                return
            }
        }
        panelController.toggle(relativeTo: sender)
    }

    /// Matches the button highlight to panel visibility once the current click has finished.
    ///
    /// AppKit clears the highlight when a button's click tracking ends, so setting it inside the action is lost.
    private func syncHighlight() {
        DispatchQueue.main.async { [weak self] in
            guard let self else {
                return
            }
            self.statusItem.button?.highlight(self.panelController.isOpen)
        }
    }
}
