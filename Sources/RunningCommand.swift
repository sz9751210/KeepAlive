import Foundation

struct RunningCommand {
    let pid: pid_t
    let elapsed: String
    let command: String
}

/// Foreground commands currently running in the user's terminals, shells excluded.
func runningCommands() -> [RunningCommand] {
    let ps = Process()
    ps.executableURL = URL(fileURLWithPath: "/bin/ps")
    ps.arguments = ["-xww", "-o", "pid=,pgid=,stat=,tty=,etime=,command="]
    let pipe = Pipe()
    ps.standardOutput = pipe
    guard (try? ps.run()) != nil else { return [] }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    ps.waitUntilExit()

    let shells: Set<String> = ["zsh", "bash", "sh", "fish", "login", "tmux", "screen"]
    return String(decoding: data, as: UTF8.self).split(separator: "\n").compactMap { line in
        let f = line.split(separator: " ", maxSplits: 5, omittingEmptySubsequences: true)
        guard f.count == 6, let pid = pid_t(f[0]), f[0] == f[1],
              f[2].contains("+"), f[3] != "??" else { return nil }
        let command = f[5].trimmingCharacters(in: .whitespaces)
        let words = command.split(separator: " ")
        guard let first = words.first else { return nil }
        var name = (String(first) as NSString).lastPathComponent
        if name.hasPrefix("-") { name.removeFirst() }
        // A bare shell is just an idle prompt; a shell with a script argument is real work.
        if shells.contains(name) && (words.count == 1 || words[1].hasPrefix("-") && words[1] != "-c") { return nil }
        if ["login", "tmux", "screen"].contains(name) { return nil }
        return RunningCommand(pid: pid, elapsed: String(f[4]), command: command)
    }
}
