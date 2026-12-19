import AppKit
import StayLitCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var appModel: AppModel?
    private var settingsWindowController: SettingsWindowController?
    private var panelController: GlassPanelController?
    private var statusController: StatusController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        installMainMenu()

        let appModel = AppModel()
        let settingsWindowController = SettingsWindowController(appModel: appModel)
        let panelController = GlassPanelController(
            appModel: appModel,
            onOpenSettings: {
                settingsWindowController.show()
            },
            onQuit: {
                NSApp.terminate(nil)
            }
        )
        let statusController = StatusController(appModel: appModel, panelController: panelController)

        self.appModel = appModel
        self.settingsWindowController = settingsWindowController
        self.panelController = panelController
        self.statusController = statusController

        appModel.onVisualStateChange = { [weak statusController] visualState, effectiveState in
            statusController?.update(visualState: visualState, effectiveState: effectiveState)
        }

        appModel.start()
        statusController.update(visualState: appModel.visualState, effectiveState: appModel.effectiveState)
    }

    func applicationWillTerminate(_ notification: Notification) {
        panelController?.close()
        appModel?.shutdown()
    }

    private func installMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(
            withTitle: "Quit StayLit",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(
            withTitle: "Close Window",
            action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w"
        )
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        NSApp.mainMenu = mainMenu
    }
}
