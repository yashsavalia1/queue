import Carbon
import Cocoa
import WebKit

// The Linear API key lives in the Keychain, never in settings.json or the page.
enum LinearKeychain {
    private static let item: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword, kSecAttrService: "Queue", kSecAttrAccount: "linear-api-key",
    ]

    static func read() -> String? {
        var query = item
        query[kSecReturnData] = true
        var found: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess, let data = found as? Data else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    static func save(_ key: String?) {
        SecItemDelete(item as CFDictionary)
        guard let key, !key.isEmpty else { return }
        var query = item
        query[kSecValueData] = Data(key.utf8)
        let status = SecItemAdd(query as CFDictionary, nil)
        if status != errSecSuccess { NSLog("Queue: saving Linear key to Keychain failed: \(status)") }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, WKScriptMessageHandler, WKScriptMessageHandlerWithReply {
    private static let linearApiUrl = URL(string: "https://api.linear.app/graphql")!
    private var window: NSWindow!
    private var web: WKWebView!
    private var statusItem: NSStatusItem!
    private var hotKey: EventHotKeyRef?
    private var wasPinnedBeforeFullScreen = false
    private let storeDirectory: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Queue", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()
    private var tasksFile: URL { storeDirectory.appendingPathComponent("tasks.json") }
    private var settingsFile: URL { storeDirectory.appendingPathComponent("settings.json") }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let config = WKWebViewConfiguration()
        config.userContentController.addUserScript(WKUserScript(
            source: "window.__TASKS = \(loadJSON(tasksFile, fallback: "[]")); window.__SETTINGS = \(loadJSON(settingsFile, fallback: "{}"));",
            injectionTime: .atDocumentStart, forMainFrameOnly: true))
        for handler in ["save", "settings", "chrome", "open"] { config.userContentController.add(self, name: handler) }
        config.userContentController.addScriptMessageHandler(self, contentWorld: .page, name: "linear")

        web = WKWebView(frame: .zero, configuration: config)
        web.setValue(false, forKey: "drawsBackground")
        let page = Bundle.main.url(forResource: "index", withExtension: "html")!
        web.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())

        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 560),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.title = "Queue"
        window.titlebarAppearsTransparent = true
        window.minSize = NSSize(width: 340, height: 300)
        window.contentView = web
        window.delegate = self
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

    @objc func openSettings() {
        if !(window.isVisible && NSApp.isActive) { toggleWindow() }
        web.evaluateJavaScript("openSettings()")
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
        window.collectionBehavior = isPinned ? [.canJoinAllSpaces, .fullScreenAuxiliary] : [.fullScreenPrimary]
        guard isPinned, let screen = NSScreen.main?.visibleFrame else { return }
        let margin: CGFloat = 12
        window.setFrameTopLeftPoint(NSPoint(x: screen.maxX - window.frame.width - margin, y: screen.maxY - margin))
    }

    @objc func togglePinned(_ sender: NSMenuItem) {
        guard !window.styleMask.contains(.fullScreen) else { return }
        let isPinned = window.level != .floating
        setPinned(isPinned)
        sender.state = isPinned ? .on : .off
    }

    // A pinned window can't be a full-screen Space of its own, so it unpins first and re-pins on the way out.
    @objc func toggleQueueFullScreen() {
        if !window.styleMask.contains(.fullScreen) {
            wasPinnedBeforeFullScreen = window.level == .floating
            setPinned(false)
        }
        window.toggleFullScreen(nil)
    }

    // The green button on a pinned window would only zoom it; make it go properly full screen.
    func windowShouldZoom(_ window: NSWindow, toFrame newFrame: NSRect) -> Bool {
        toggleQueueFullScreen()
        return false
    }

    func windowDidExitFullScreen(_ notification: Notification) {
        if wasPinnedBeforeFullScreen { setPinned(true) }
    }

    // An unreadable file is set aside instead of being overwritten by the next save.
    private func loadJSON(_ file: URL, fallback: String) -> String {
        guard let data = try? Data(contentsOf: file) else { return fallback }
        if (try? JSONSerialization.jsonObject(with: data)) != nil {
            return String(decoding: data, as: UTF8.self)
        }
        let backup = storeDirectory.appendingPathComponent(
            "\(file.deletingPathExtension().lastPathComponent).corrupt-\(Int(Date().timeIntervalSince1970)).json")
        try? FileManager.default.moveItem(at: file, to: backup)
        return fallback
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        switch message.name {
        case "save": write(message.body, to: tasksFile)
        case "settings": write(message.body, to: settingsFile)
        case "chrome": paintWindowChrome(message.body as? [String: Any] ?? [:])
        case "open": openLinearLink(message.body as? String)
        default: break
        }
    }

    // Only Linear links leave the app; anything else the page asks to open is ignored.
    private func openLinearLink(_ link: String?) {
        guard let link, let url = URL(string: link), url.scheme == "https", url.host == "linear.app" else { return }
        NSWorkspace.shared.open(url)
    }

    // The page calls Linear through here: the key stays native and the request isn't subject to CORS.
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        let body = message.body as? [String: Any] ?? [:]
        switch body["action"] as? String {
        case "hasKey":
            replyHandler(LinearKeychain.read() != nil, nil)
        case "setKey":
            LinearKeychain.save((body["key"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines))
            replyHandler(LinearKeychain.read() != nil, nil)
        case "graphql":
            sendLinearQuery(body, reply: replyHandler)
        default:
            replyHandler(nil, "Unknown Linear action")
        }
    }

    private func sendLinearQuery(_ body: [String: Any], reply: @escaping (Any?, String?) -> Void) {
        guard let key = LinearKeychain.read() else { return reply(nil, "No Linear API key saved") }
        var request = URLRequest(url: Self.linearApiUrl)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(key, forHTTPHeaderField: "Authorization")
        request.httpBody = try? JSONSerialization.data(withJSONObject: [
            "query": body["query"] as? String ?? "", "variables": body["variables"] as? [String: Any] ?? [:],
        ])
        URLSession.shared.dataTask(with: request) { data, _, error in
            let json = data.flatMap { try? JSONSerialization.jsonObject(with: $0) }
            DispatchQueue.main.async {
                if let json { reply(json, nil) }
                else { reply(nil, error?.localizedDescription ?? "Linear sent back an unreadable response") }
            }
        }.resume()
    }

    private func write(_ body: Any, to file: URL) {
        guard let json = body as? String else { return }
        do { try Data(json.utf8).write(to: file, options: .atomic) }
        catch { NSLog("Queue: save failed for \(file.lastPathComponent): \(error)") }
    }

    // Titlebar matches the theme's page color; traffic lights follow its light/dark.
    private func paintWindowChrome(_ chrome: [String: Any]) {
        let channels = (chrome["background"] as? String ?? "")
            .components(separatedBy: CharacterSet(charactersIn: "0123456789.").inverted)
            .compactMap(Double.init)
        if channels.count >= 3 {
            window.backgroundColor = NSColor(srgbRed: channels[0] / 255, green: channels[1] / 255,
                                             blue: channels[2] / 255, alpha: 1)
        }
        switch chrome["appearance"] as? String {
        case "dark": window.appearance = NSAppearance(named: .darkAqua)
        case "light": window.appearance = NSAppearance(named: .aqua)
        default: window.appearance = nil
        }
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
    add("Queue", [("Settings…", "openSettings", ","), ("-", "", ""),
                  ("Hide Queue", "hide:", "h"), ("-", "", ""), ("Quit Queue", "terminate:", "q")])
    add("Edit", [("Undo", "undo:", "z"), ("Redo", "redo:", "Z"), ("-", "", ""),
                 ("Cut", "cut:", "x"), ("Copy", "copy:", "c"), ("Paste", "paste:", "v"),
                 ("Select All", "selectAll:", "a")])
    add("Window", [("Show or Hide Queue  ⌃⌥Q", "toggleWindow", ""), ("Pin to Top Right", "togglePinned:", "P"),
                   ("Enter Full Screen", "toggleQueueFullScreen", "f"), ("-", "", ""),
                   ("Minimize", "performMiniaturize:", "m"), ("Close", "performClose:", "w")])
    let windowMenu = bar.item(withTitle: "Window")?.submenu
    windowMenu?.item(withTitle: "Pin to Top Right")?.state = .on
    windowMenu?.item(withTitle: "Enter Full Screen")?.keyEquivalentModifierMask = [.control, .command]
    return bar
}

let app = NSApplication.shared
// Menu bar app with no Dock icon: only accessory apps can float over other apps' full-screen Spaces.
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.mainMenu = buildMenu()
app.run()
