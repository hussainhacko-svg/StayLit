import AppKit
import StayLitCore
import SwiftUI

private final class GlassPanel: NSPanel {
    var onCancel: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }
}

@MainActor
final class GlassPanelController {
    private let appModel: AppModel
    private let countdownClock = PanelCountdownClock()
    private let onOpenSettings: () -> Void
    private let onQuit: () -> Void

    private var panel: GlassPanel?
    private var hostingView: NSHostingView<PanelView>?
    private weak var anchorButton: NSStatusBarButton?
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var localKeyMonitor: Any?

    var isOpen: Bool {
        panel != nil
    }

    init(
        appModel: AppModel,
        onOpenSettings: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.appModel = appModel
        self.onOpenSettings = onOpenSettings
        self.onQuit = onQuit
    }

    func toggle(relativeTo statusButton: NSStatusBarButton) {
        if isOpen {
            close()
        } else {
            open(relativeTo: statusButton)
        }
    }

    func open(relativeTo statusButton: NSStatusBarButton) {
        close()
        anchorButton = statusButton

        let view = PanelView(
            appModel: appModel,
            countdownClock: countdownClock,
            onOpenSettings: { [weak self] in
                self?.close()
                self?.onOpenSettings()
            },
            onQuit: { [weak self] in
                self?.close()
                self?.onQuit()
            }
        )

        let hostingView = NSHostingView(rootView: view)
        hostingView.sizingOptions = [.intrinsicContentSize]
        hostingView.layoutSubtreeIfNeeded()
        let contentSize = hostingView.fittingSize

        let containerView = GlassContainerView.make(wrapping: hostingView, cornerRadius: 18)
        let panel = GlassPanel(
            contentRect: NSRect(origin: .zero, size: contentSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.hidesOnDeactivate = false
        panel.contentView = containerView
        panel.onCancel = { [weak self] in
            self?.close()
        }

        self.hostingView = hostingView
        self.panel = panel

        positionPanel(panel, size: contentSize, relativeTo: statusButton)
        syncCountdownTicker()
        installEventMonitors()

        panel.makeKeyAndOrderFront(nil)
    }

    func close() {
        countdownClock.stop()
        removeEventMonitors()
        panel?.orderOut(nil)
        panel = nil
        hostingView = nil
        anchorButton = nil
    }

    func syncCountdownTicker() {
        guard isOpen else {
            countdownClock.stop()
            return
        }
        if appModel.manualTrigger.expirationDate != nil {
            countdownClock.start()
        } else {
            countdownClock.stop()
        }
        updatePanelSizeIfNeeded()
    }

    private func updatePanelSizeIfNeeded() {
        guard let panel, let hostingView, let anchorButton else {
            return
        }
        hostingView.layoutSubtreeIfNeeded()
        let targetSize = hostingView.fittingSize
        if abs(panel.frame.width - targetSize.width) > 0.5 || abs(panel.frame.height - targetSize.height) > 0.5 {
            positionPanel(panel, size: targetSize, relativeTo: anchorButton)
        }
    }

    private func positionPanel(_ panel: NSPanel, size: NSSize, relativeTo statusButton: NSStatusBarButton) {
        guard let buttonWindow = statusButton.window else {
            return
        }
        let buttonRectInWindow = statusButton.convert(statusButton.bounds, to: nil)
        let buttonRectOnScreen = buttonWindow.convertToScreen(buttonRectInWindow)
        let visibleFrame = (buttonWindow.screen ?? NSScreen.main)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)

        let horizontalMargin: CGFloat = 8
        let verticalGap: CGFloat = 6

        var originX = buttonRectOnScreen.midX - (size.width / 2)
        originX = max(visibleFrame.minX + horizontalMargin, originX)
        originX = min(visibleFrame.maxX - size.width - horizontalMargin, originX)

        var originY = buttonRectOnScreen.minY - size.height - verticalGap
        originY = max(visibleFrame.minY + horizontalMargin, originY)

        panel.setFrame(NSRect(x: round(originX), y: round(originY), width: size.width, height: size.height), display: true)
    }

    private func installEventMonitors() {
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.close()
            }
        }

        localMouseMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            let eventWindowNumber = event.windowNumber
            MainActor.assumeIsolated {
                guard let self, let panel = self.panel else {
                    return
                }
                if eventWindowNumber == panel.windowNumber {
                    return
                }
                if let anchorNumber = self.anchorButton?.window?.windowNumber,
                   eventWindowNumber == anchorNumber {
                    return
                }
                self.close()
            }
            return event
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            if event.keyCode == 53 {
                MainActor.assumeIsolated {
                    self?.close()
                }
                return nil
            }
            return event
        }
    }

    private func removeEventMonitors() {
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
            self.globalMouseMonitor = nil
        }
        if let localMouseMonitor {
            NSEvent.removeMonitor(localMouseMonitor)
            self.localMouseMonitor = nil
        }
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
    }
}
