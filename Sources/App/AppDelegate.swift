import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var windowController: NSWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        configureMainMenu()
        let browser = BrowserViewController()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1120, height: 760),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Büyük Liste"
        window.titlebarAppearsTransparent = true
        window.contentViewController = browser
        window.minSize = NSSize(width: 760, height: 500)
        window.center()
        let controller = NSWindowController(window: window)
        windowController = controller
        controller.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    private func configureMainMenu() {
        let menu = NSMenu()
        let appItem = NSMenuItem()
        menu.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Büyük Liste Hakkında", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Büyük Liste’den Çık", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let fileItem = NSMenuItem()
        menu.addItem(fileItem)
        let fileMenu = NSMenu(title: "Dosya")
        fileMenu.addItem(withTitle: "Klasör Aç…", action: #selector(BrowserViewController.chooseFolder), keyEquivalent: "o")
        fileMenu.addItem(withTitle: "Seçileni Aç", action: #selector(BrowserViewController.openSelection), keyEquivalent: "\r")
        fileItem.submenu = fileMenu
        NSApp.mainMenu = menu
    }
}

