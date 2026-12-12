import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSMenuItemValidation {
    private var windowController: MainWindowController?
    private var recentMenu: NSMenu!

    @discardableResult
    private func ensureWindowControllerReady() -> MainWindowController {
        if let wc = windowController { return wc }
        let wc = MainWindowController()
        windowController = wc
        wc.showWindow(nil)
        wc.restoreSession()
        return wc
    }

    func applicationWillFinishLaunching(_ notification: Notification) {
        // We add our own "Full Screen" item; stop AppKit from inserting its
        // "Enter Full Screen" / "Exit Full Screen" item into the View menu.
        UserDefaults.standard.register(defaults: ["NSFullScreenMenuItemEverywhere": false])
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        EditorShortcuts.install()
        installZoomShortcut()
        buildMenu()
        _ = ensureWindowControllerReady()
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let wc = windowController else { return .terminateNow }
        return wc.reviewUnsavedChanges() ? .terminateNow : .terminateCancel
    }

    func applicationWillTerminate(_ notification: Notification) {
        windowController?.saveSession()
    }

    func application(_ sender: NSApplication, openFile filename: String) -> Bool {
        ensureWindowControllerReady().openFile(URL(fileURLWithPath: filename))
        return true
    }

    // MARK: - Menu bar

    private func buildMenu() {
        let main = NSMenu()

        // App menu
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "About LiteEdit", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit LiteEdit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)

        // File menu
        let fileItem = NSMenuItem()
        let fileMenu = NSMenu(title: "File")
        fileMenu.addItem(item("New File", #selector(doNew), "n"))
        fileMenu.addItem(item("Open...", #selector(doOpen), "o"))
        fileMenu.addItem(item("Open Folder...", #selector(doOpenFolder), "O"))

        recentMenu = NSMenu(title: "Open Recent")
        recentMenu.delegate = self
        let recentItem = NSMenuItem(title: "Open Recent", action: nil, keyEquivalent: "")
        recentItem.submenu = recentMenu
        fileMenu.addItem(recentItem)

        fileMenu.addItem(.separator())
        fileMenu.addItem(item("Save", #selector(doSave), "s"))
        fileMenu.addItem(item("Save As...", #selector(doSaveAs), "S"))
        fileMenu.addItem(.separator())
        fileMenu.addItem(item("Close Tab", #selector(doClose), "w"))
        fileItem.submenu = fileMenu
        main.addItem(fileItem)

        // Edit menu
        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenu.addItem(.separator())
        // No target: routed through the responder chain to the focused EditorViewController.
        editMenu.addItem(withTitle: "Toggle Comment", action: #selector(EditorViewController.toggleComment(_:)), keyEquivalent: "/")
        editItem.submenu = editMenu
        main.addItem(editItem)

        // Find menu
        let findItem = NSMenuItem()
        let findMenu = NSMenu(title: "Find")
        findMenu.addItem(item("Find...", #selector(doFind), "f"))
        findMenu.addItem(item("Go to Line...", #selector(doGoToLine), "g"))
        findMenu.addItem(.separator())
        findMenu.addItem(item("Quick Open...", #selector(doQuickOpen), "p"))
        findItem.submenu = findMenu
        main.addItem(findItem)

        // View menu
        let viewItem = NSMenuItem()
        let viewMenu = NSMenu(title: "View")
        viewMenu.addItem(item("Toggle Sidebar", #selector(doToggleSidebar), "b"))
        viewMenu.addItem(.separator())
        viewMenu.addItem(item("Zoom In", #selector(doZoomIn), "+"))
        viewMenu.addItem(item("Zoom Out", #selector(doZoomOut), "-"))
        viewMenu.addItem(item("Reset", #selector(doResetZoom), "0"))
        viewMenu.addItem(.separator())
        let fullScreen = item("Full Screen", #selector(doToggleFullScreen), "f")
        fullScreen.keyEquivalentModifierMask = [.control, .command]
        viewMenu.addItem(fullScreen)
        viewItem.submenu = viewMenu
        main.addItem(viewItem)

        // Window menu
        let winItem = NSMenuItem()
        let winMenu = NSMenu(title: "Window")
        winMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.miniaturize(_:)), keyEquivalent: "m")
        winMenu.addItem(withTitle: "Zoom", action: #selector(NSWindow.zoom(_:)), keyEquivalent: "")
        winItem.submenu = winMenu
        main.addItem(winItem)

        NSApp.mainMenu = main
        NSApp.windowsMenu = winMenu
    }

    private func item(_ title: String, _ action: Selector, _ key: String) -> NSMenuItem {
        let mi = NSMenuItem(title: title, action: action, keyEquivalent: key)
        mi.target = self
        return mi
    }

    /// The menu shows Zoom In as Cmd++ (Cmd+Shift+= on US layouts), the
    /// macOS convention; also accept plain Cmd+= like other Mac apps do.
    private func installZoomShortcut() {
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let mods = event.modifierFlags.intersection([.command, .shift, .option, .control])
            guard let self = self, mods == .command,
                  event.charactersIgnoringModifiers == "=" else { return event }
            self.doZoomIn()
            return nil
        }
    }

    // MARK: - NSMenuDelegate (Open Recent)

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === recentMenu else { return }
        menu.removeAllItems()

        let recentFiles = RecentItems.files
        let recentFolders = RecentItems.folders

        if recentFolders.isEmpty && recentFiles.isEmpty {
            let empty = NSMenuItem(title: "No Recent Items", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
            return
        }

        if !recentFolders.isEmpty {
            let header = NSMenuItem(title: "Folders", action: nil, keyEquivalent: "")
            header.isEnabled = false
            menu.addItem(header)
            for url in recentFolders {
                let mi = NSMenuItem(title: url.lastPathComponent, action: #selector(openRecentFolder(_:)), keyEquivalent: "")
                mi.target = self
                mi.toolTip = url.path
                mi.representedObject = url
                mi.image = NSImage(systemSymbolName: "folder", accessibilityDescription: nil)
                mi.image?.size = NSSize(width: 14, height: 14)
                menu.addItem(mi)
            }
        }

        if !recentFiles.isEmpty {
            if !recentFolders.isEmpty { menu.addItem(.separator()) }
            let header = NSMenuItem(title: "Files", action: nil, keyEquivalent: "")
            header.isEnabled = false
            menu.addItem(header)
            for url in recentFiles {
                let mi = NSMenuItem(title: url.lastPathComponent, action: #selector(openRecentFile(_:)), keyEquivalent: "")
                mi.target = self
                mi.toolTip = url.path
                mi.representedObject = url
                mi.image = NSImage(systemSymbolName: "doc", accessibilityDescription: nil)
                mi.image?.size = NSSize(width: 14, height: 14)
                menu.addItem(mi)
            }
        }

        menu.addItem(.separator())
        let clear = NSMenuItem(title: "Clear Recent", action: #selector(doClearRecent), keyEquivalent: "")
        clear.target = self
        menu.addItem(clear)
    }

    @objc private func openRecentFile(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        ensureWindowControllerReady().openFile(url)
    }

    @objc private func openRecentFolder(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        ensureWindowControllerReady().openFolderDirect(url)
    }

    @objc private func doClearRecent() {
        RecentItems.clearAll()
    }

    // MARK: - Actions

    @objc func doNew()           { ensureWindowControllerReady().newDocument() }
    @objc func doOpen()          { ensureWindowControllerReady().openDocument() }
    @objc func doOpenFolder()    { ensureWindowControllerReady().openFolder() }
    @objc func doSave()          { ensureWindowControllerReady().saveDocument() }
    @objc func doSaveAs()        { ensureWindowControllerReady().saveDocumentAs() }
    @objc func doClose()         { ensureWindowControllerReady().closeCurrentTab() }
    @objc func doFind()          { ensureWindowControllerReady().showFind() }
    @objc func doGoToLine()      { ensureWindowControllerReady().showGoToLine() }
    @objc func doQuickOpen()     { ensureWindowControllerReady().showQuickOpen() }
    @objc func doToggleSidebar() { ensureWindowControllerReady().toggleSidebar() }
    @objc func doZoomIn()        { ensureWindowControllerReady().zoomIn() }
    @objc func doZoomOut()       { ensureWindowControllerReady().zoomOut() }
    @objc func doResetZoom()     { ensureWindowControllerReady().resetZoom() }
    /// Routed through here (not NSWindow.toggleFullScreen directly) so AppKit
    /// doesn't retitle the item "Enter/Exit Full Screen".
    @objc func doToggleFullScreen() { ensureWindowControllerReady().window?.toggleFullScreen(nil) }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(doToggleFullScreen) {
            let isFull = windowController?.window?.styleMask.contains(.fullScreen) ?? false
            menuItem.state = isFull ? .on : .off
        }
        return true
    }
}
