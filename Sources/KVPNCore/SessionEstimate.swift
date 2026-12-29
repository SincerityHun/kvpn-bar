import Foundation

/// A local reminder based on process uptime. The gateway does not supply this deadline.
public struct SessionEstimate: Equatable {
    public static let defaultHours = 10
    private static let preferences: UserDefaults = {
        let domain = "local.kvpnbar.desktop"
        if Bundle.main.bundleIdentifier == domain { return .standard }
        return UserDefaults(suiteName: domain) ?? .standard
    }()
    public static var hours: Int {
        get {
            let value = preferences.integer(forKey: "estimatedSessionHours")
            return (1...24).contains(value) ? value : defaultHours
        }
        set {
            guard (1...24).contains(newValue) else { return }
            preferences.set(newValue, forKey: "estimatedSessionHours")
        }
    }

    public let durationHours: Int
    public let remaining: Int
    public let deadline: Date
    public var warn: Bool { (1...1800).contains(remaining) }
    public var minutesLeft: Int { max(0, (remaining + 59) / 60) }

    public init?(_ state: VPNState, hours: Int = Self.hours, now: Date = Date()) {
        guard state.phase == .configured, let elapsed = state.elapsed, elapsed >= 0, (1...24).contains(hours) else { return nil }
        durationHours = hours
        remaining = hours * 3600 - elapsed
        deadline = now.addingTimeInterval(TimeInterval(remaining))
    }
    public var label: String {
        guard remaining > 0 else { return "예상 시간 경과" }
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm"
        let left = minutesLeft >= 60 ? "\(minutesLeft / 60)시간 \(minutesLeft % 60)분" : "\(minutesLeft)분"
        return "\(fmt.string(from: deadline)) · 약 \(left) 남음"
    }
}
