import Foundation

public enum Phase: String, Codable {
    case offline, authenticating, connecting, configured, uncertain, ambiguous, unavailable
    public var title: String {
        switch self {
        case .offline: return "연결 안 됨"
        case .authenticating: return "로그인 진행 중"
        case .connecting: return "터널 설정 확인 중"
        case .configured: return "연결됨"
        case .uncertain: return "인터페이스 확인 필요"
        case .ambiguous: return "여러 연결 감지"
        case .unavailable: return "상태 조회 실패"
        }
    }
}

public struct VPNState: Codable, Equatable {
    public var phase: Phase
    public var managed = false
    public var pid: Int?
    public var elapsed: Int?
    public var interface: String?
    public var address: String?
    public var received: UInt64?
    public var sent: UInt64?
    public var server: String { "kvpn.kaist.ac.kr" }
    public var sessionExpiresAt: Date? { nil }
    public init(_ phase: Phase) { self.phase = phase }

    public var elapsedText: String {
        guard let n = elapsed else { return "—" }
        return String(format: "%02d:%02d:%02d", n / 3600, n / 60 % 60, n % 60)
    }
    public static func bytes(_ n: UInt64?) -> String {
        guard let n else { return "—" }
        return ByteCountFormatter.string(fromByteCount: Int64(clamping: n), countStyle: .file)
    }
    public var summary: String {
        let owner = managed ? "KVPN Bar" : "외부 연결 · 읽기 전용"
        return """
        KAIST VPN  ·  \(phase.title)\(pid != nil || managed ? "  [\(owner)]" : "")
        서버         \(server)
        실행 시간    \(elapsedText)
        인터페이스   \(interface ?? "—")
        VPN IP       \(address ?? "—")
        수신 / 송신  \(Self.bytes(received)) / \(Self.bytes(sent))
        예상 만료    \(SessionEstimate(self)?.label ?? "—")
        """
    }
    public func json() throws -> String {
        var obj = try JSONSerialization.jsonObject(with: JSONEncoder().encode(self)) as! [String: Any]
        obj["server"] = server
        obj["sessionExpiresAt"] = NSNull()
        if let estimate = SessionEstimate(self) {
            obj["estimatedExpiry"] = ISO8601DateFormatter().string(from: estimate.deadline)
            obj["assumedSessionHours"] = estimate.durationHours
            obj["estimatedRemainingSeconds"] = max(0, estimate.remaining)
        }
        obj["reachabilityTested"] = false
        return String(decoding: try JSONSerialization.data(withJSONObject: obj, options: .sortedKeys), as: UTF8.self)
    }
}

struct Tunnel {
    let pid: Int
    let seconds: Int
    let parent: Int

    static func elapsed(_ text: String) -> Int? {
        let a = text.split(separator: "-")
        guard (1...2).contains(a.count), let time = a.last else { return nil }
        let parts = time.split(separator: ":")
        guard (2...3).contains(parts.count) else { return nil }
        var n = 0
        for part in parts {
            guard let i = Int(part), (0...99).contains(i) else { return nil }
            n = 60 * n + i
        }
        guard let days = Int(a.count == 2 ? String(a[0]) : "0"), (0...99999).contains(days) else { return nil }
        return days * 86400 + n
    }
    static func parse(_ row: String) -> Tunnel? {
        let p = row.split(whereSeparator: \.isWhitespace)
        guard p.count >= 6, let pid = Int(p[0]), let parent = Int(p[1]), let seconds = elapsed(String(p[2])),
              p[3] == "openconnect", ["kvpn.kaist.ac.kr", "https://kvpn.kaist.ac.kr", "https://kvpn.kaist.ac.kr/"].contains(String(p.last!))
        else { return nil }
        return Tunnel(pid: pid, seconds: seconds, parent: parent)
    }
}

enum Probe {
    static func routedTunnels(_ routes: String) -> Set<String> {
        var names = Set<String>()
        for line in routes.split(separator: "\n") {
            let f = line.split(whereSeparator: \.isWhitespace)
            guard f.count >= 4, f[2].contains("U"), !f[2].contains("R"),
                  f[3].range(of: #"^(utun|tun|ppp)[0-9]+$"#, options: .regularExpression) != nil else { continue }
            names.insert(String(f[3]))
        }
        return names
    }

    static func applyNetwork(_ state: inout VPNState, routes: String, interfaces: String, counters: String) {
        let routed = routedTunnels(routes)
        guard routed.count == 1, let name = routed.first else {
            if routed.count > 1 { state.phase = .uncertain }
            return
        }
        var active = false
        for line in interfaces.split(separator: "\n") {
            if !line.hasPrefix("\t") && !line.hasPrefix(" ") {
                active = line.hasPrefix(name + ":") && line.contains("<UP,") && line.contains("POINTOPOINT") && line.contains("RUNNING")
            } else if active {
                let f = line.split(whereSeparator: \.isWhitespace)
                if f.count >= 4, f[0] == "inet", f[2] == "-->", f[1] == f[3] {
                    state.address = String(f[1])
                    state.interface = name
                    state.phase = .configured
                }
            }
        }
        guard state.interface != nil else { return }
        for row in counters.split(separator: "\n") {
            let f = row.split(whereSeparator: \.isWhitespace)
            if f.count >= 10, f[0] == name[...], f[2].hasPrefix("<Link") {
                state.received = UInt64(f[5])
                state.sent = UInt64(f[8])
                break
            }
        }
    }
}
