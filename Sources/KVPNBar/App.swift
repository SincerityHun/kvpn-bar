import AppKit
import SwiftUI
import UserNotifications
import ServiceManagement
import KVPNCore

@MainActor
final class Dashboard: ObservableObject {
    @Published var state = VPNState(.unavailable)
    @Published var checked: Date?
    @Published var busy = false
    @Published var error: String?
    @Published var page = 0
    @Published var confirm: String?
    @Published var history = [String]()
    @Published var showTime = UserDefaults.standard.object(forKey: "time") as? Bool ?? true {
        didSet { UserDefaults.standard.set(showTime, forKey: "time"); updateIcon?() }
    }
    @Published var manual = UserDefaults.standard.bool(forKey: "manual") {
        didSet { UserDefaults.standard.set(manual, forKey: "manual") }
    }
    @Published var alerts = UserDefaults.standard.bool(forKey: "alerts") {
        didSet { UserDefaults.standard.set(alerts, forKey: "alerts") }
    }
    @Published var remind = UserDefaults.standard.integer(forKey: "remind") {
        didSet { UserDefaults.standard.set(remind, forKey: "remind"); resetReminder() }
    }
    @Published var hours = SessionEstimate.hours {
        didSet { SessionEstimate.hours = hours; refresh() }
    }
    var estimate: SessionEstimate? {
        SessionEstimate(state, hours: hours, now: checked ?? Date())
    }
    @Published var atLogin = SMAppService.mainApp.status == .enabled
    private var refreshing = false
    private var lastGood: VPNState?
    private var didRemind = false
    private var reminderArmed = false
    private var timer: Timer?
    var updateIcon: (() -> Void)?
    var dismiss: (() -> Void)?

    func start() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    func refresh() {
        guard !refreshing else { return }
        refreshing = true
        Task {
            let next = await Task.detached(priority: .utility) { Manager.state() }.value
            refreshing = false
            if next.pid != state.pid || next.managed != state.managed { confirm = nil }
            state = next
            checked = Date()
            updateIcon?()
            guard next.phase != .unavailable else { return }
            if lastGood?.phase != next.phase {
                Manager.record(next.phase)
                if page == 2 { readHistory() }
                if lastGood?.phase == .configured && next.phase == .uncertain {
                    notify("터널 상태 확인 필요", "네트워크 전환 또는 터널 설정을 확인하세요.")
                }
                if lastGood?.pid != nil && next.phase == .offline && !busy {
                    notify("KAIST VPN 연결 종료", "필요하면 메뉴바에서 다시 로그인하세요.")
                }
            }
            if next.pid != lastGood?.pid { resetReminder() }
            lastGood = next
            if alerts, let estimate, estimate.warn, let pid = next.pid {
                let store = UserDefaults.standard
                let previous = store.double(forKey: "warnedDeadline")
                if store.integer(forKey: "warnedPID") != pid || abs(previous - estimate.deadline.timeIntervalSince1970) > 10 {
                    store.set(pid, forKey: "warnedPID")
                    store.set(estimate.deadline.timeIntervalSince1970, forKey: "warnedDeadline")
                    notify("KAIST VPN 예상 만료까지 약 \(estimate.minutesLeft)분",
                           "\(hours)시간 기준 추정치입니다. 알림을 눌러 현재 연결을 확인하세요.")
                }
            }
            if let elapsed = next.elapsed, remind > 0, next.phase == .configured {
                if elapsed < remind * 60 { reminderArmed = true }
                else if reminderArmed && !didRemind {
                    didRemind = true
                    notify("VPN 사용 시간 알림", "연결 후 \(remind)분이 지났습니다. 세션 상태를 확인하세요.")
                }
            }
        }
    }
    private func resetReminder() {
        didRemind = false
        reminderArmed = (state.elapsed ?? 0) < remind * 60
    }
    func setNotices(_ value: Bool) {
        guard value else { alerts = false; return }
        Task {
            do {
                alerts = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
                if !alerts { error = "시스템 설정에서 KVPN Bar 알림을 허용해 주세요." }
            } catch { self.error = error.localizedDescription }
        }
    }
    private func notify(_ title: String, _ message: String) {
        guard alerts else { return }
        let c = UNMutableNotificationContent()
        c.title = title
        c.body = message
        c.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil)) { _ in }
    }
    func readHistory() {
        history = ((try? String(contentsOf: Manager.events, encoding: .utf8)) ?? "")
            .components(separatedBy: .newlines).filter { !$0.isEmpty }.suffix(40).reversed()
    }
    func setAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            atLogin = SMAppService.mainApp.status == .enabled
            if enabled && !atLogin { error = "시스템 설정에서 로그인 항목을 허용해 주세요." }
        } catch { self.error = error.localizedDescription }
    }
    func terminal(_ action: String) {
        let file = (manual && action == "Connect") ? "Manual" : action
        guard let cmd = Bundle.main.url(forResource: file, withExtension: "command"),
              let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal")
        else { error = "터미널 또는 연결 실행 파일을 찾을 수 없습니다."; return }
        NSWorkspace.shared.open([cmd], withApplicationAt: terminal, configuration: .init()) { _, failure in
            Task { @MainActor in
                if let failure { self.error = failure.localizedDescription }
                else { self.dismiss?() }
            }
        }
    }
    func execute(_ action: String) {
        guard !busy, state.managed, let pid = state.pid else { return }
        confirm = nil
        busy = true
        Task {
            defer { busy = false; refresh() }
            do {
                try await Task.detached { try Manager.disconnect(expectedPID: pid) }.value
                if action == "reconnect" { terminal("Connect") }
            } catch { self.error = error.localizedDescription }
        }
    }
}

@MainActor
final class Delegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    private let model = Dashboard()
    private lazy var menuPanel = MenuPanel(model: model)
    private var item: NSStatusItem!
    private var dashboardWindow: NSWindow?
    private var compact = false
    private var previousTimePreference: Bool?
    private var diagnosticLines = [String]()
    private func diagnose(_ event: String) {
        guard CommandLine.arguments.contains("--diagnose-menu"), diagnosticLines.count < 16 else { return }
        let w = item.button?.window
        let frame = w?.frame ?? .zero
        let line = "\(event): requested=\(item.isVisible) time=\(item.button?.title.isEmpty == false) frame=\(frame) visible=\(w?.isVisible == true) onScreen=\(w?.occlusionState.contains(.visible) == true) rightArea=\(String(describing: NSScreen.main?.auxiliaryTopRightArea)) panel=\(dashboardWindow?.isVisible == true)"
        diagnosticLines.append(line)
        try? Manager.prepare()
        try? diagnosticLines.joined(separator: "\n").write(to: Manager.directory.appendingPathComponent("menu-layout.txt"), atomically: true, encoding: .utf8)
    }
    func applicationDidFinishLaunching(_ note: Notification) {
        // Supply an initial position on notched displays. A saved user position takes priority.
        if NSScreen.screens.contains(where: { $0.auxiliaryTopRightArea != nil }) {
            UserDefaults.standard.register(defaults: ["NSStatusItem Preferred Position KVPNBar": 230.0])
        }
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = "KVPNBar"
        item.button?.target = self
        item.button?.action = #selector(toggle)
        item.button?.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        item.button?.imagePosition = .imageLeading
        UNUserNotificationCenter.current().delegate = self
        model.updateIcon = { [weak self] in self?.icon() }
        model.dismiss = { [weak self] in
            self?.menuPanel.dismiss()
            self?.dashboardWindow?.orderOut(nil)
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil)
        icon()
        model.start()
        if CommandLine.arguments.contains("--show-panel") { showDashboard() }
        if CommandLine.arguments.contains("--diagnose-menu"), CommandLine.arguments.contains("--show-popup") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                guard let self, !self.menuPanel.isVisible, self.dashboardWindow?.isVisible != true else { return }
                self.toggle()
            }
        }
        NotificationCenter.default.addObserver(self, selector: #selector(screenChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    @objc private func screenChanged() {
        if menuPanel.isVisible { menuPanel.dismiss() }
        compact = false
        icon()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showDashboard()
        return true
    }

    private func showDashboard() {
        menuPanel.dismiss()
        if dashboardWindow == nil {
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: MenuPlacement.size),
                                  styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
            window.title = "KVPN Bar"
            window.isReleasedWhenClosed = false
            window.contentViewController = NSHostingController(rootView: Panel(model: model)
                .frame(width: MenuPlacement.size.width, height: MenuPlacement.size.height))
            window.collectionBehavior = [.moveToActiveSpace]
            window.center()
            dashboardWindow = window
        }
        model.page = 0
        model.confirm = nil
        model.refresh()
        NSApp.activate(ignoringOtherApps: true)
        dashboardWindow?.makeKeyAndOrderFront(nil)
        diagnose("dashboard")
    }

    private func checkPlacement() {
        diagnose("layout")
        guard !compact, model.showTime, item.button?.title.isEmpty == false,
              let screen = item.button?.window?.screen ?? NSScreen.main,
              let right = screen.auxiliaryTopRightArea else { return }
        let frame = item.button?.window?.frame ?? .zero
        if frame.minX < right.minX || frame.maxX > right.maxX || frame.isEmpty {
            compact = true
            icon()
        }
    }
    @objc private func wake() { model.refresh() }
    private func icon() {
        let s = model.state
        let warning = model.estimate?.warn == true
        let image = NSImage(systemSymbolName: warning ? "exclamationmark.shield.fill" : s.phase.symbol,
                            accessibilityDescription: warning ? "KVPN · 예상 만료 임박" : "KVPN · " + s.phase.title)
        image?.isTemplate = true
        if previousTimePreference != model.showTime {
            compact = false
            previousTimePreference = model.showTime
        }
        let timed = model.showTime && !compact && s.phase == .configured
        item.button?.image = image
        item.button?.title = timed ? " " + String(s.elapsedText.dropLast(3)) : ""
        item.button?.imagePosition = timed ? .imageLeading : .imageOnly
        let width = timed ? NSStatusItem.variableLength : NSStatusItem.squareLength
        if item.length != width { item.length = width }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.checkPlacement() }
        item.button?.toolTip = "KAIST VPN · \(s.phase.title)\n실행 시간 \(s.elapsedText)\n예상 만료 \(model.estimate?.label ?? "—")"
    }
    @objc private func toggle() {
        guard let button = item.button else { return }
        if menuPanel.isVisible { menuPanel.dismiss(); return }
        dashboardWindow?.orderOut(nil)
        model.page = 0
        model.confirm = nil
        model.refresh()
        let click: NSPoint?
        switch NSApp.currentEvent?.type {
        case .leftMouseUp, .leftMouseDown: click = NSEvent.mouseLocation
        default: click = nil
        }
        menuPanel.present(under: button, click: click)
        diagnose("popup \(menuPanel.frame)")
    }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier {
            await showDashboard()
        }
    }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

@main
enum KVPNApplication {
    @MainActor static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = Delegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
