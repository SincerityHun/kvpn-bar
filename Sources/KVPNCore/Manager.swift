import Foundation
import Darwin

public struct Problem: LocalizedError {
    let message: String
    public init(_ message: String) { self.message = message }
    public var errorDescription: String? { message }
}

public enum Manager {
    public static let home = FileManager.default.homeDirectoryForCurrentUser
    public static let original = Installation.backend(app: Installation.runningApp, home: home).path
    public static let directory = home.appendingPathComponent("Library/Application Support/KVPNBar")
    public static let events = directory.appendingPathComponent("events.log")
    static let socket = directory.appendingPathComponent("control.sock").path
    static let target = "kvpn:0.0"
    static let tmux = ["/opt/homebrew/bin/tmux", "/usr/local/bin/tmux"].first(where: FileManager.default.isExecutableFile) ?? "/opt/homebrew/bin/tmux"
    static let options = ["-f", "/dev/null", "-S", socket]
    static let sessionError = Problem("KVPN Bar에서 시작한 단일 연결만 제어할 수 있습니다.")

    public static func prepare() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    }
    public static func record(_ phase: Phase) {
        do {
            try prepare()
            let line = ISO8601DateFormatter().string(from: Date()) + "  " + phase.title + "\n"
            var lines = (try? String(contentsOf: events, encoding: .utf8))?.split(separator: "\n").suffix(199).map(String.init) ?? []
            if lines.last?.hasSuffix("  " + phase.title) == true { return }
            lines.append(line.trimmingCharacters(in: .newlines))
            try (lines.joined(separator: "\n") + "\n").write(to: events, atomically: true, encoding: .utf8)
        } catch { /* Status remains usable when history is unavailable. */ }
    }

    // Never record command output. Only the parsers below see local process information.
    static func read(_ executable: String, _ args: [String], allowNoMatch: Bool = false) throws -> String {
        let p = Process(), out = Pipe()
        p.executableURL = URL(fileURLWithPath: executable)
        p.arguments = args
        p.standardInput = FileHandle.nullDevice
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        var env = ProcessInfo.processInfo.environment
        env.removeValue(forKey: "TMUX")
        env.removeValue(forKey: "TMUX_PANE")
        if executable != tmux { env["LC_ALL"] = "C" }
        p.environment = env
        try p.run()
        let bytes = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus == 0 || (allowNoMatch && p.terminationStatus == 1) else {
            throw Problem("상태 명령을 실행할 수 없습니다 (\(p.executableURL!.lastPathComponent)).")
        }
        return String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func pane() -> Int? {
        guard FileManager.default.fileExists(atPath: socket),
              let value = try? read(tmux, options + ["display-message", "-p", "-t", target, "#{pane_pid}"]) else { return nil }
        return Int(value)
    }
    static func belongs(_ t: Tunnel, to pid: Int) -> Bool {
        var current = t.parent
        for _ in 0..<8 {
            if current == pid { return true }
            guard current > 1, let text = try? read("/bin/ps", ["-p", String(current), "-o", "ppid="]),
                  let next = Int(text) else { return false }
            current = next
        }
        return false
    }
    public static func state() -> VPNState {
        do {
            let panePID = pane()
            let ids = try read("/usr/bin/pgrep", ["-x", "openconnect"], allowNoMatch: true)
            let all = ids.split(separator: "\n")
            var tunnels = [Tunnel]()
            if !ids.isEmpty {
                let rows = try read("/bin/ps", ["-ww", "-p", all.joined(separator: ","), "-o", "pid=,ppid=,etime=,ucomm=,args="])
                tunnels = rows.components(separatedBy: .newlines).compactMap(Tunnel.parse)
            }
            guard let t = tunnels.first else {
                var s = VPNState(panePID == nil ? .offline : .authenticating)
                s.managed = panePID != nil
                return s
            }
            guard tunnels.count == 1 else { return VPNState(.ambiguous) }
            var s = VPNState(t.seconds < 30 ? .connecting : .uncertain)
            s.pid = t.pid
            s.elapsed = t.seconds
            s.managed = panePID.map { belongs(t, to: $0) } ?? false
            // Multiple clients or multiple routed tunnels cannot be attributed safely.
            guard all.count == 1 else { s.phase = .uncertain; return s }
            let routes = try read("/usr/sbin/netstat", ["-rn", "-f", "inet"])
            let interfaces = try read("/sbin/ifconfig", ["-a"])
            let counters = (try? read("/usr/sbin/netstat", ["-ibn"])) ?? ""
            Probe.applyNetwork(&s, routes: routes, interfaces: interfaces, counters: counters)
            return s
        } catch { return VPNState(.unavailable) }
    }

    static func control(_ args: [String]) throws {
        _ = try read(tmux, options + args)
    }
    public static func disconnect(expectedPID: Int? = nil) throws {
        guard let owner = pane() else { throw sessionError }
        let s = state()
        guard s.managed, s.pid != nil, expectedPID == nil || expectedPID == s.pid, pane() == owner else { throw sessionError }
        try control(["send-keys", "-t", target, "C-c"])
        for _ in 0..<40 {
            if pane() == nil && state().phase == .offline { record(.offline); return }
            Thread.sleep(forTimeInterval: 0.25)
        }
        throw Problem("연결 종료를 확인하지 못했습니다. 상태를 다시 확인하세요.")
    }

    public static func replace(_ path: String, _ args: [String]) throws -> Never {
        var argv = ([path] + args).map { strdup($0) } + [nil]
        execv(path, &argv)
        throw Problem("실행 파일을 열 수 없습니다. \(path)")
    }

    public static func start(args: [String], detach: Bool, cli: URL, reconnect: Bool) throws -> Never {
        try prepare()
        guard FileManager.default.isExecutableFile(atPath: original) else { throw Problem("kaist-openconnect를 찾지 못했습니다. 설치 상태를 확인하세요.") }
        guard FileManager.default.isExecutableFile(atPath: tmux) else { throw Problem("tmux가 필요합니다. brew install tmux") }
        guard isatty(STDIN_FILENO) == 1 else { throw Problem("로그인은 터미널에서 실행하세요.") }
        if reconnect { try disconnect() }
        guard state().phase == .offline else { throw Problem("이미 연결이 있거나 상태를 확인할 수 없습니다. kvpn-bar status로 확인하세요.") }
        // A dedicated tmux server keeps the upstream interactive client alive after detach.
        // The user's normal tmux server, terminal history and login prompts stay separate.
        try control(["new-session", "-d", "-s", "kvpn", "-x", "96", "-y", "30",
                     "/usr/bin/env", original] + args)
        guard let owner = pane() else { throw Problem("로그인 창을 시작하지 못했습니다.") }
        record(.authenticating)
        if detach {
            let helper = Process()
            helper.executableURL = cli
            helper.arguments = ["_detach", String(owner)]
            helper.standardInput = FileHandle.nullDevice
            helper.standardOutput = FileHandle.nullDevice
            helper.standardError = FileHandle.nullDevice
            try helper.run()
        }
        try attach()
    }

    public static func attach() throws -> Never {
        guard pane() != nil else { throw sessionError }
        unsetenv("TMUX")
        unsetenv("TMUX_PANE")
        try replace(tmux, options + ["attach-session", "-t", "kvpn"])
    }

    public static func detachWhenReady(_ owner: Int) {
        for _ in 0..<900 {
            Thread.sleep(forTimeInterval: 1)
            guard pane() == owner else { return }
            let s = state()
            if s.managed && s.phase == .configured && pane() == owner {
                record(.configured)
                try? control(["detach-client", "-s", "kvpn"])
                return
            }
        }
    }
}
