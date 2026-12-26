import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    enum Mode {
        case off, indefinite
        case until(Date)
        case process(pid_t, String)
    }

    private let blocker = SleepBlocker()
    private var mode = Mode.off
    private var ticker: Timer?
    private var watcher: DispatchSourceProcess?

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let menu = NSMenu()
    let statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    let commandMenu = NSMenu()
    var toggleItem: NSMenuItem!
    var displayItem: NSMenuItem!

    var keepDisplayOn: Bool {
        get { UserDefaults.standard.bool(forKey: "keepDisplayOn") }
        set { UserDefaults.standard.set(newValue, forKey: "keepDisplayOn") }
    }
    private var isOn: Bool { if case .off = mode { return false } else { return true } }

    func applicationDidFinishLaunching(_ notification: Notification) {
        menu.autoenablesItems = false
        menu.delegate = self
        statusLine.isEnabled = false
        menu.addItem(statusLine)
        menu.addItem(.separator())
        toggleItem = add("", #selector(toggle), to: menu)

        let timed = NSMenu()
        for (title, minutes) in [("30 分鐘", 30), ("1 小時", 60), ("2 小時", 120), ("4 小時", 240), ("8 小時", 480)] {
            add(title, #selector(startTimed(_:)), to: timed).tag = minutes
        }
        addSubmenu("開啟一段時間", timed)

        commandMenu.autoenablesItems = false
        addSubmenu("直到指令跑完", commandMenu)

        menu.addItem(.separator())
        displayItem = add("螢幕也保持開啟", #selector(toggleDisplay), to: menu)
        menu.addItem(.separator())
        add("結束 KeepAlive", #selector(quit), to: menu)

        statusItem.menu = menu
        refresh()
    }

    func applicationWillTerminate(_ notification: Notification) { blocker.disable() }

    func menuWillOpen(_ menu: NSMenu) {
        commandMenu.removeAllItems()
        let commands = runningCommands()
        if commands.isEmpty {
            let empty = NSMenuItem(title: "終端機目前沒有執行中的指令", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            commandMenu.addItem(empty)
        }
        for c in commands {
            let item = add("\(shorten(c.command))（已執行 \(c.elapsed)）", #selector(startWatching(_:)), to: commandMenu)
            item.tag = Int(c.pid)
            item.representedObject = c.command
            item.toolTip = "PID \(c.pid)\n\(c.command)"
        }
        refresh()
    }

    // MARK: Actions

    @objc private func toggle() { isOn ? stop() : start(.indefinite) }

    @objc private func startTimed(_ item: NSMenuItem) {
        start(.until(Date().addingTimeInterval(Double(item.tag) * 60)))
    }

    @objc private func startWatching(_ item: NSMenuItem) {
        let pid = pid_t(item.tag)
        start(.process(pid, item.representedObject as? String ?? "PID \(pid)"))
        guard isOn else { return }
        let source = DispatchSource.makeProcessSource(identifier: pid, eventMask: .exit, queue: .main)
        source.setEventHandler { [weak self] in self?.stop() }
        source.resume()
        watcher = source
        // The command may have finished while the menu was open.
        if kill(pid, 0) != 0 { stop() }
    }

    @objc private func toggleDisplay() {
        keepDisplayOn.toggle()
        if isOn && !blocker.enable(keepDisplayOn: keepDisplayOn) { fail() }
        refresh()
    }

    @objc private func quit() { NSApp.terminate(nil) }

    // MARK: State

    func start(_ newMode: Mode) {
        stop()
        guard blocker.enable(keepDisplayOn: keepDisplayOn) else { fail(); return }
        mode = newMode
        if case .until = newMode {
            let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
            RunLoop.main.add(t, forMode: .common) // keeps counting while the menu is open
            ticker = t
        }
        refresh()
    }

    private func stop() {
        ticker?.invalidate(); ticker = nil
        watcher?.cancel(); watcher = nil
        blocker.disable()
        mode = .off
        refresh()
    }

    private func tick() {
        if case .until(let end) = mode, end <= Date() { stop() } else { refresh() }
    }

    private func fail() {
        stop()
        let alert = NSAlert()
        alert.messageText = "無法開啟防睡眠"
        alert.informativeText = "macOS 拒絕了這次要求，請再試一次。"
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    func refresh() {
        switch mode {
        case .off: statusLine.title = "目前：正常睡眠"
        case .indefinite: statusLine.title = "防睡眠中：直到手動關閉"
        case .until(let end):
            let s = max(0, Int(end.timeIntervalSinceNow.rounded(.up)))
            statusLine.title = String(format: "防睡眠中：剩餘 %d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
        case .process(_, let command): statusLine.title = "防睡眠中：等待 \(shorten(command))"
        }
        toggleItem.title = isOn ? "關閉防睡眠" : "開啟防睡眠"
        displayItem.state = keepDisplayOn ? .on : .off
        let label = isOn ? "KeepAlive：防睡眠中" : "KeepAlive：正常睡眠"
        statusItem.button?.image = NSImage(systemSymbolName: isOn ? "cup.and.saucer.fill" : "cup.and.saucer",
                                           accessibilityDescription: label)
        statusItem.button?.toolTip = label
    }

    // MARK: Helpers

    private func shorten(_ s: String) -> String { s.count > 45 ? s.prefix(44) + "…" : s }

    @discardableResult
    private func add(_ title: String, _ action: Selector, to menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return item
    }

    private func addSubmenu(_ title: String, _ submenu: NSMenu) {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = submenu
        menu.addItem(item)
    }
}
