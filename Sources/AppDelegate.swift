import AppKit
import ServiceManagement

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
    var loginItem: NSMenuItem!
    var updateItem: NSMenuItem!
    var updater = Updater()
    private var updateTimer: Timer?
    var notifier = Notifier()
    var readBattery: () -> Battery? = Battery.read
    private var batteryMonitor: BatteryMonitor?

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
        loginItem = add("登入時自動啟動", #selector(toggleLogin), to: menu)
        menu.addItem(.separator())
        updateItem = add("", #selector(update), to: menu)
        add("結束 KeepAlive", #selector(quit), to: menu)

        statusItem.menu = menu
        refresh()

        batteryMonitor = BatteryMonitor { [weak self] in self?.batteryChanged() }
        checkForUpdate()
        let timer = Timer(timeInterval: 24 * 60 * 60, repeats: true) { [weak self] _ in self?.checkForUpdate() }
        RunLoop.main.add(timer, forMode: .common)
        updateTimer = timer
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
        source.setEventHandler { [weak self] in self?.finish() }
        source.resume()
        watcher = source
        // The command may have finished while the menu was open.
        if kill(pid, 0) != 0 { finish() }
    }

    @objc private func toggleDisplay() {
        keepDisplayOn.toggle()
        if isOn && !blocker.enable(keepDisplayOn: keepDisplayOn) { fail() }
        refresh()
    }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled { try service.unregister() } else { try service.register() }
        } catch where service.status != .requiresApproval {
            showAlert("無法變更自動啟動", error.localizedDescription)
        } catch {}
        // The user turned it off in System Settings, so only they can turn it back on there.
        if service.status == .requiresApproval {
            showAlert("需要你的允許", "請在「系統設定 > 一般 > 登入項目」中開啟 KeepAlive。")
            SMAppService.openSystemSettingsLoginItems()
        }
        refresh()
    }

    @objc private func update() {
        if updater.availableVersion == nil { checkForUpdate(reportResult: true) } else { installUpdate() }
    }

    @objc private func quit() { NSApp.terminate(nil) }

    // MARK: Updates

    private func checkForUpdate(reportResult: Bool = false) {
        updater.check { [weak self] result in
            guard let self = self else { return }
            self.refresh()
            guard reportResult else { return }
            switch result {
            case .available: self.installUpdate(confirm: true)
            case .upToDate: self.showAlert("已是最新版本", "目前版本是 \(self.updater.currentVersion)。")
            case .failed: self.showAlert("無法檢查更新", "請檢查網路連線後再試一次。")
            }
        }
    }

    private func installUpdate(confirm: Bool = false) {
        guard let version = updater.availableVersion, !updater.isInstalling else { return }
        if confirm || isOn {
            let detail = isOn ? "更新會重新啟動 KeepAlive，目前的防睡眠會中斷，需要重新開啟。" : "KeepAlive 會重新啟動。"
            guard showAlert("更新到 \(version)？", detail, buttons: ["更新", "稍後"]) == .alertFirstButtonReturn else { return }
        }
        updater.install { [weak self] reason in
            self?.refresh()
            self?.showAlert("更新失敗", reason)
        }
        refresh()
    }

    // MARK: State

    func start(_ newMode: Mode) {
        stop()
        if let battery = readBattery(), battery.isLow {
            showAlert("電量不足", "電量剩 \(battery.level)%，請先接上電源再開啟防睡眠。")
            return
        }
        guard blocker.enable(keepDisplayOn: keepDisplayOn) else { fail(); return }
        mode = newMode
        notifier.requestPermission()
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

    /// Ends a session that ran its course, as opposed to one the user turned off.
    private func finish() {
        switch mode {
        case .until: notifier.send("時間到", "已恢復正常睡眠。")
        case .process(_, let command): notifier.send("指令已結束", "\(shorten(command))\n已恢復正常睡眠。")
        case .off, .indefinite: break
        }
        stop()
    }

    func batteryChanged() {
        guard isOn, let battery = readBattery(), battery.isLow else { return }
        stop()
        notifier.send("電量不足，已關閉防睡眠", "電量剩 \(battery.level)%，接上電源後可重新開啟。")
    }

    private func tick() {
        if case .until(let end) = mode, end <= Date() { finish() } else { refresh() }
    }

    private func fail() {
        stop()
        showAlert("無法開啟防睡眠", "macOS 拒絕了這次要求，請再試一次。")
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
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        updateItem.isEnabled = !updater.isInstalling
        if updater.isInstalling {
            updateItem.title = "更新中…"
        } else if let version = updater.availableVersion {
            updateItem.title = "更新到 \(version)"
        } else {
            updateItem.title = "檢查更新（目前 \(updater.currentVersion)）"
        }
        let label = isOn ? "KeepAlive：防睡眠中" : "KeepAlive：正常睡眠"
        statusItem.button?.image = NSImage(systemSymbolName: isOn ? "cup.and.saucer.fill" : "cup.and.saucer",
                                           accessibilityDescription: label)
        statusItem.button?.toolTip = label
    }

    // MARK: Helpers

    @discardableResult
    private func showAlert(_ title: String, _ detail: String, buttons: [String] = []) -> NSApplication.ModalResponse {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        buttons.forEach { alert.addButton(withTitle: $0) }
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal()
    }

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
