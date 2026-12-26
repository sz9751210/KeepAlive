import Foundation

/// Finds newer GitHub releases and installs them with the bundled install.sh.
final class Updater {
    enum CheckResult { case available, upToDate, failed }

    let currentVersion: String
    private(set) var availableVersion: String?
    private(set) var isInstalling = false
    private let releaseURL: URL

    init(currentVersion: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0",
         releaseURL: URL = URL(string: "https://api.github.com/repos/sz9751210/KeepAlive/releases/latest")!) {
        self.currentVersion = currentVersion
        self.releaseURL = releaseURL
    }

    static func isNewer(_ version: String, than current: String) -> Bool {
        version.compare(current, options: .numeric) == .orderedDescending
    }

    /// Calls back on the main queue.
    func check(completion: @escaping (CheckResult) -> Void) {
        struct Release: Decodable { let tag_name: String }
        let request = URLRequest(url: releaseURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        URLSession.shared.dataTask(with: request) { data, _, _ in
            let release = data.flatMap { try? JSONDecoder().decode(Release.self, from: $0) }
            DispatchQueue.main.async {
                guard let tag = release?.tag_name else { completion(.failed); return }
                let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
                let newer = Self.isNewer(version, than: self.currentVersion)
                self.availableVersion = newer ? version : nil
                completion(newer ? .available : .upToDate)
            }
        }.resume()
    }

    /// On success the script quits and reopens the app, so only failures call back.
    func install(onFailure: @escaping (String) -> Void) {
        guard !isInstalling else { return }
        guard let script = Bundle.main.path(forResource: "install", ofType: "sh") else {
            onFailure("找不到更新程式，請重新安裝 KeepAlive。")
            return
        }
        // A file, not a pipe: the script outlives this process.
        let log = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/KeepAlive-update.log")
        FileManager.default.createFile(atPath: log.path, contents: nil)
        guard let output = try? FileHandle(forWritingTo: log) else {
            onFailure("無法寫入更新記錄 \(log.path)。")
            return
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [script]
        process.environment = ProcessInfo.processInfo.environment.merging(["KEEPALIVE_APP": Bundle.main.bundlePath]) { $1 }
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = output
        process.terminationHandler = { [weak self] _ in
            let text = (try? String(contentsOf: log, encoding: .utf8)) ?? ""
            let reason = text.split(separator: "\n").last.map(String.init) ?? "更新程式意外結束"
            DispatchQueue.main.async {
                self?.isInstalling = false
                onFailure(reason)
            }
        }
        do {
            isInstalling = true
            try process.run()
        } catch {
            isInstalling = false
            onFailure(error.localizedDescription)
        }
    }
}
