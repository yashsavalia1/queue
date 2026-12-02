import Carbon
import Cocoa
import WebKit

final class AppDelegate: NSObject, NSApplicationDelegate, WKScriptMessageHandler {
    private var window: NSWindow!
    private var web: WKWebView!
    private var statusItem: NSStatusItem!
    private var hotKey: EventHotKeyRef?
    private let store: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Queue", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("tasks.json")
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let config = WKWebViewConfiguration()
        config.userContentController.addUserScript(WKUserScript(
            source: "window.__TASKS = \(loadTasks());", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        config.userContentController.add(self, name: "save")

        web = WKWebView(frame: .zero, configuration: config)
        web.setValue(false, forKey: "drawsBackground")
        let page = Bundle.main.url(forResource: "index", withExtension: "html")!
        web.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())

        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 560),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.title = "Queue"
        window.titlebarAppearsTransparent = true
        // Matches the page's --bg so the titlebar blends into the content.
        window.backgroundColor = NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                ? NSColor(srgbRed: 0x11 / 255.0, green: 0x11 / 255.0, blue: 0x13 / 255.0, alpha: 1)
                : NSColor(srgbRed: 0xfb / 255.0, green: 0xfb / 255.0, blue: 0xfc / 255.0, alpha: 1)
        }
        window.minSize = NSSize(width: 340, height: 300)
        window.contentView = web
        window.isReleasedWhenClosed = false
        setPinned(true)
        window.makeKeyAndOrderFront(nil)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "list.number", accessibilityDescription: "Queue")
        statusItem.button?.target = self
        statusItem.button?.action = #selector(toggleWindow)
        registerHotKey()
    }

    // Hidden or behind another app: bring it up ready to type. Already in front: hide it.
    @objc func toggleWindow() {
        if window.isVisible && NSApp.isActive {
            window.orderOut(nil)
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        web.evaluateJavaScript("document.getElementById('new').focus()")
    }

    // Carbon hot keys work system-wide without asking for Accessibility access.
    private func registerHotKey() {
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            Unmanaged<AppDelegate>.fromOpaque(context!).takeUnretainedValue().toggleWindow()
            return noErr
        }, 1, &pressed, Unmanaged.passUnretained(self).toOpaque(), nil)
        let queueHotKeyId = EventHotKeyID(signature: OSType(0x5155_4555), id: 1) // "QUEU"
        RegisterEventHotKey(UInt32(kVK_ANSI_Q), UInt32(controlKey | optionKey), queueHotKeyId,
                            GetApplicationEventTarget(), 0, &hotKey)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !window.isVisible { toggleWindow() }
        return true
    }

    // Pinned = floats above other apps on every Space, docked to the top-right corner.
    private func setPinned(_ isPinned: Bool) {
        window.level = isPinned ? .floating : .normal
        window.collectionBehavior = isPinned ? [.canJoinAllSpaces, .fullScreenAuxiliary] : []
        guard isPinned, let screen = NSScreen.main?.visibleFrame else { return }
        let margin: CGFloat = 12
        window.setFrameTopLeftPoint(NSPoint(x: screen.maxX - window.frame.width - margin, y: screen.maxY - margin))
    }

    @objc func togglePinned(_ sender: NSMenuItem) {
        let isPinned = window.level != .floating
        setPinned(isPinned)
        sender.state = isPinned ? .on : .off
    }

    // An unreadable file is set aside instead of being overwritten by the next save.
    private func loadTasks() -> String {
        guard let data = try? Data(contentsOf: store) else { return "[]" }
        if (try? JSONSerialization.jsonObject(with: data)) is [Any] {
            return String(decoding: data, as: UTF8.self)
        }
        let backup = store.deletingLastPathComponent()
            .appendingPathComponent("tasks.corrupt-\(Int(Date().timeIntervalSince1970)).json")
        try? FileManager.default.moveItem(at: store, to: backup)
        return "[]"
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let json = message.body as? String else { return }
        do { try Data(json.utf8).write(to: store, options: .atomic) }
        catch { NSLog("Queue: save failed: \(error)") }
    }

    // Closing only hides the window; the menu bar icon and hot key bring it back.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

// Edit menu is what makes ⌘C/⌘V/⌘A/⌘Z work inside the web view.
func buildMenu() -> NSMenu {
    let bar = NSMenu()
    func add(_ title: String, _ items: [(String, String, String)]) {
        let menu = NSMenu(title: title)
        for (name, action, key) in items {
            if name == "-" { menu.addItem(.separator()) }
            else { menu.addItem(withTitle: name, action: Selector(action), keyEquivalent: key) }
        }
        bar.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = menu
    }
    add("Queue", [("Hide Queue", "hide:", "h"), ("-", "", ""), ("Quit Queue", "terminate:", "q")])
    add("Edit", [("Undo", "undo:", "z"), ("Redo", "redo:", "Z"), ("-", "", ""),
                 ("Cut", "cut:", "x"), ("Copy", "copy:", "c"), ("Paste", "paste:", "v"),
                 ("Select All", "selectAll:", "a")])
    add("Window", [("Show or Hide Queue  ⌃⌥Q", "toggleWindow", ""), ("Pin to Top Right", "togglePinned:", "P"), ("-", "", ""),
                   ("Minimize", "performMiniaturize:", "m"), ("Close", "performClose:", "w")])
    bar.item(withTitle: "Window")?.submenu?.item(withTitle: "Pin to Top Right")?.state = .on
    return bar
}

let app = NSApplication.shared
// Menu bar app with no Dock icon: only accessory apps can float over other apps' full-screen Spaces.
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.mainMenu = buildMenu()
app.run()
