import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private let appModel: AppModel
    private var window: NSWindow?

    init(appModel: AppModel) {
        self.appModel = appModel
        super.init()
    }

    func show() {
        appModel.refreshLaunchAtLoginState(clearingError: window == nil)

        if let window {
            bringToFront(window)
            return
        }

        let hostingController = NSHostingController(rootView: SettingsView(appModel: appModel))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 460),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "StayLit Settings"
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentViewController = hostingController
        window.center()

        self.window = window
        bringToFront(window)
    }

    func windowDidBecomeKey(_ notification: Notification) {
        // Login Items approval may have changed in System Settings while this window was inactive.
        appModel.refreshLaunchAtLoginState()
    }

    private func bringToFront(_ window: NSWindow) {
        if window.isMiniaturized {
            window.deminiaturize(nil)
        }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        // macOS may decline activation for an accessory app; still show the window above other apps.
        window.orderFrontRegardless()
    }

    func windowWillClose(_ notification: Notification) {
        // Release the Settings window, SwiftUI hierarchy, and any displayed app icons on close.
        window = nil
    }
}
