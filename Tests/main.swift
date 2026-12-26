// Drives the real menu items and checks what macOS reports through pmset.
// Plain executable because XCTest needs full Xcode, not just the Command Line Tools.
import AppKit

setvbuf(stdout, nil, _IONBF, 0)
var failures = 0

func heldAssertions() -> String {
    let pmset = Process()
    pmset.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
    pmset.arguments = ["-g", "assertions"]
    let pipe = Pipe()
    pmset.standardOutput = pipe
    guard (try? pmset.run()) != nil else { return "pmset failed" }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    pmset.waitUntilExit()
    return String(decoding: data, as: UTF8.self).split(separator: "\n")
        .filter { $0.contains("pid \(getpid())(") }
        .map { $0.contains("PreventUserIdleDisplaySleep") ? "display" : $0.contains("PreventUserIdleSystemSleep") ? "system" : "other" }
        .sorted().joined(separator: "+")
}

func check(_ name: String, _ expected: String) { compare(name, heldAssertions(), expected) }

func compare(_ name: String, _ actual: String, _ expected: String) {
    if actual != expected { failures += 1 }
    print(actual == expected ? "PASS" : "FAIL", name, "expected [\(expected)] got [\(actual)]")
}

func press(_ item: NSMenuItem) { item.menu!.performActionForItem(at: item.menu!.index(of: item)) }
func wait(_ seconds: Double) { RunLoop.main.run(until: Date().addingTimeInterval(seconds)) }

/// An updater that reads a local file shaped like GitHub's release URL.
func fakeUpdater(current: String, latest: String) -> Updater {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("keepalive-tests/releases/tag")
    try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let file = folder.appendingPathComponent(latest)
    try! Data().write(to: file)
    return Updater(currentVersion: current, releaseURL: file)
}

/// Records notifications instead of asking macOS to show them.
final class FakeNotifier: Notifier {
    var titles: [String] = []
    override func requestPermission() {}
    override func send(_ title: String, _ body: String) { titles.append(title) }
    func take() -> String { defer { titles = [] }; return titles.joined(separator: ",") }
}
let notifier = FakeNotifier()
var battery: Battery?

func runTests(_ delegate: AppDelegate) {
    compare("offers newer release", delegate.updateItem.title, "更新到 1.10.0")
    let current = fakeUpdater(current: "1.10.0", latest: "v1.9.0")
    var result: Updater.CheckResult?
    current.check { result = $0 }
    wait(0.5)
    compare("ignores older release", "\(result!)", "upToDate")
    // A repository without releases redirects to /releases instead of a tag.
    let noTag = URLResponse(url: URL(string: "https://github.com/a/b/releases")!, mimeType: nil, expectedContentLength: 0, textEncodingName: nil)
    compare("rejects a page without a tag", Updater.version(from: noTag) ?? "none", "none")

    delegate.keepDisplayOn = false
    delegate.refresh()
    check("starts off", "")
    press(delegate.toggleItem); check("toggle on", "system")
    press(delegate.displayItem); check("keep display on", "display+system")
    press(delegate.displayItem); check("allow display sleep", "system")
    press(delegate.toggleItem); check("toggle off", "")
    compare("no notice when turned off by hand", notifier.take(), "")

    let timed = delegate.menu.items.first { $0.title == "開啟一段時間" }!.submenu!
    press(timed.items[1]); check("timed session", "system")
    delegate.start(.until(Date().addingTimeInterval(2))); check("short session", "system")
    wait(3.5); check("session expired", "")
    compare("notifies when time is up", notifier.take(), "時間到")

    battery = Battery(level: 21, isDischarging: true)
    press(delegate.toggleItem); delegate.batteryChanged(); check("battery above the limit", "system")
    battery = Battery(level: 20, isDischarging: false)
    delegate.batteryChanged(); check("low but charging", "system")
    battery = Battery(level: 20, isDischarging: true)
    delegate.batteryChanged(); check("low battery turns off", "")
    compare("notifies on low battery", notifier.take(), "電量不足，已關閉防睡眠")
    var alertShown = false
    let closeAlert = Timer(timeInterval: 0.5, repeats: false) { _ in
        alertShown = NSApp.modalWindow != nil
        NSApp.abortModal()
    }
    RunLoop.main.add(closeAlert, forMode: .common)
    press(delegate.toggleItem); check("refuses to start on low battery", "")
    compare("explains the refusal", "\(alertShown)", "true")
    battery = nil

    // script(1) gives sleep a terminal, so it is listed like a real foreground command.
    let command = Process()
    command.executableURL = URL(fileURLWithPath: "/usr/bin/script")
    command.arguments = ["-q", "/dev/null", "sleep", "4"]
    command.standardInput = FileHandle.nullDevice
    command.standardOutput = FileHandle.nullDevice
    try! command.run()
    wait(1)
    delegate.menuWillOpen(delegate.menu)
    if let item = delegate.commandMenu.items.first(where: { $0.title.hasPrefix("sleep 4") }) {
        press(item); check("follow command", "system")
        wait(5); check("command finished", "")
        compare("notifies when the command ends", notifier.take(), "指令已結束")
    } else {
        failures += 1
        print("FAIL running command not listed")
    }
    print(failures == 0 ? "All tests passed" : "\(failures) failed")
    exit(failures == 0 ? 0 : 1)
}

let app = NSApplication.shared
let delegate = AppDelegate()
delegate.updater = fakeUpdater(current: "1.9.0", latest: "v1.10.0")
delegate.notifier = notifier
delegate.readBattery = { battery }
app.delegate = delegate
app.setActivationPolicy(.accessory)
DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { RunLoop.main.perform { runTests(delegate) } }
app.run()
