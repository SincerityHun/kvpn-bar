import SwiftUI
import KVPNCore

extension Phase {
    var symbol: String {
        switch self {
        case .configured: return "lock.shield.fill"
        case .offline: return "shield.slash"
        case .connecting, .authenticating: return "arrow.triangle.2.circlepath"
        default: return "exclamationmark.shield"
        }
    }
    var tint: Color {
        switch self {
        case .configured: return Color(red: 0.05, green: 0.65, blue: 0.45)
        case .offline: return .secondary
        case .connecting, .authenticating: return .blue
        default: return .orange
        }
    }
}

struct Panel: View {
    @ObservedObject var model: Dashboard
    private var state: VPNState { model.state }
    @State private var reveal = false
    private func tool(_ symbol: String, _ hint: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: 24, height: 24).contentShape(Rectangle())
        }.buttonStyle(.plain).help(hint).accessibilityLabel(hint)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                if model.page == 0 {
                    Image(systemName: "shield.lefthalf.filled").font(.system(size: 17)).foregroundStyle(.blue)
                    Text("KVPN Bar").font(.system(size: 15, weight: .bold))
                    Spacer()
                    tool("arrow.clockwise", "상태 새로고침") { model.refresh() }
                    tool("clock.arrow.circlepath", "연결 기록") { model.readHistory(); model.page = 2 }
                    tool("gearshape", "설정") { model.page = 1 }
                } else {
                    tool("chevron.left", "뒤로") { model.page = 0 }
                    Text(model.page == 1 ? "설정" : "연결 기록").font(.headline)
                    Spacer()
                }
            }.padding(.bottom, 12)
            if model.page == 2 {
                history
            } else {
                ViewThatFits(in: .vertical) {
                    pageContent.fixedSize(horizontal: false, vertical: true)
                    ScrollView { pageContent }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            Divider().padding(.top, 10)
            if let error = model.error {
                HStack(spacing: 6) {
                    Text(error).font(.caption).foregroundStyle(.orange).lineLimit(2).help(error)
                    Spacer(minLength: 0)
                    tool("xmark", "닫기") { model.error = nil }
                }.frame(height: 28)
            } else {
                HStack {
                    if let time = model.checked {
                        Text("확인 " + time.formatted(date: .omitted, time: .standard)).monospacedDigit()
                    } else { Text("확인 중…") }
                    Spacer()
                    Button("앱 종료") { NSApp.terminate(nil) }.buttonStyle(.plain).help("VPN 연결은 유지됩니다.")
                }.font(.caption).foregroundStyle(.secondary).frame(height: 28, alignment: .bottom)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 14)
        .frame(idealWidth: MenuPlacement.size.width, idealHeight: MenuPlacement.size.height)
        .onDisappear { reveal = false }
        .onReceive(model.$page) { _ in reveal = false }
    }
    @ViewBuilder private var pageContent: some View {
        if model.page == 0 { overview } else { settings }
    }
    private var overview: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: state.phase.symbol).font(.system(size: 27, weight: .medium))
                    .foregroundStyle(state.phase.tint).frame(width: 38)
                VStack(alignment: .leading, spacing: 3) {
                    Text(model.checked == nil ? "확인 중…" : state.phase.title).font(.system(size: 17, weight: .semibold))
                    Text(state.server).foregroundStyle(.secondary).font(.caption)
                }
                Spacer()
                Circle().fill(state.phase.tint).frame(width: 8, height: 8)
            }.padding(12).background(state.phase.tint.opacity(0.11), in: RoundedRectangle(cornerRadius: 14))
            HStack(spacing: 0) {
                metric("실행 시간", state.elapsedText).help("OpenConnect 프로세스 실행 시간")
                Divider().frame(height: 28)
                metric("수신", VPNState.bytes(state.received))
                Divider().frame(height: 28)
                metric("송신", VPNState.bytes(state.sent))
            }.padding(.vertical, 3)
            Divider()
            VStack(spacing: 9) {
                detail("인터페이스", state.interface ?? "—").help("로컬 인터페이스와 경로로 판정합니다. 원격 통신은 검사하지 않습니다.")
                HStack(spacing: 5) {
                    detail("VPN 주소", state.address == nil ? "—" : (reveal ? state.address! : "•••.•••.•••.•••"))
                    if state.address != nil {
                        Button { reveal.toggle() } label: { Image(systemName: reveal ? "eye.slash" : "eye") }
                            .buttonStyle(.plain).accessibilityLabel("주소 표시 전환")
                    }
                }
                detail("예상 만료", model.estimate?.label ?? "—")
                    .foregroundStyle(model.estimate?.warn == true ? Color.orange : Color.primary)
                    .help("OpenConnect 실행 후 \(model.hours)시간으로 추정합니다. 실제 만료 시각은 다를 수 있습니다.")
            }
            Divider()
            VStack(alignment: .leading, spacing: 10) { actions }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    private func metric(_ label: String, _ value: String) -> some View {
        VStack(spacing: 5) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.system(size: 14, weight: .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        }.frame(maxWidth: .infinity)
    }
    private func detail(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).monospacedDigit().lineLimit(1)
        }
    }
    @ViewBuilder private var actions: some View {
        if model.busy {
            Text("연결 종료 확인 중…")
        } else if let action = model.confirm {
            Text(action == "disconnect" ? "VPN 연결을 종료할까요?" : "현재 연결을 끊고 다시 로그인할까요?")
            HStack(spacing: 10) {
                Button("취소") { model.confirm = nil }
                Button(action == "disconnect" ? "연결 종료" : "다시 연결", role: .destructive) {
                    model.execute(action)
                }
            }.buttonStyle(ConnectionButtonStyle())
        } else if state.phase == .offline {
            Text("터미널에서 인증을 마치면 창을 닫아도 됩니다.").hint()
            Button { model.terminal("Connect") } label: {
                Label("KAIST VPN 연결", systemImage: "lock.open").frame(maxWidth: .infinity)
            }.buttonStyle(.borderedProminent).controlSize(.large)
        } else if state.phase == .authenticating {
            Text("터미널에서 로그인을 마쳐 주세요. 취소하려면 해당 창에서 Control-C를 누르세요.").hint()
            Button("로그인 창 열기") { model.terminal("Attach") }
        } else if state.managed {
            Text(state.phase == .configured ? "KVPN Bar에서 관리 중입니다." : "OpenConnect 실행 중 · 터널 상태를 확인해 주세요.").hint()
            HStack(spacing: 10) {
                Button { model.confirm = "reconnect" } label: {
                    Label("다시 연결", systemImage: "arrow.clockwise")
                }
                Button(role: .destructive) { model.confirm = "disconnect" } label: {
                    Label("연결 종료", systemImage: "power")
                }
            }.buttonStyle(ConnectionButtonStyle())
        } else {
            Label(state.pid == nil ? "상태 확인 필요" : "외부 연결 · 읽기 전용", systemImage: "info.circle").font(.callout.weight(.medium))
            Text(state.phase == .configured ? "기존 터미널에서 연결을 관리하세요. 다음부터 이 앱으로 연결하면 여기서 종료할 수 있습니다." :
                 "연결을 구분할 수 없어 제어 기능을 껐습니다. 잠시 후 상태를 새로고침하세요.").hint()
        }
    }
    private func setting(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Text(title)
            Spacer()
            Toggle(title, isOn: isOn).labelsHidden()
        }
    }
    private var settings: some View {
        VStack(alignment: .leading, spacing: 12) {
            setting("로그인할 때 앱 열기", isOn: Binding(get: { model.atLogin }, set: model.setAtLogin))
            setting("메뉴바에 실행 시간 표시", isOn: $model.showTime)
            Divider()
            setting("인증번호 직접 입력", isOn: $model.manual)
            Text("직접 입력하면 문자나 이메일을 선택합니다. 꺼두면 기존 kvpn의 문자 자동 입력을 사용합니다.").hint()
            Divider()
            Stepper("예상 접속 시간  \(model.hours)시간", value: $model.hours, in: 1...24)
            setting("만료 30분 전 및 상태 변경 알림", isOn: Binding(get: { model.alerts }, set: model.setNotices))
            Picker("사용 시간 알림", selection: $model.remind) {
                Text("끔").tag(0)
                ForEach([30, 60, 120, 180, 240, 360, 480], id: \.self) { n in Text("\(n)분 후").tag(n) }
            }.disabled(!model.alerts)
            Text("예상 만료는 실행 시간 기준입니다. 사용 시간 알림은 별도로 설정할 수 있습니다.").hint()
        }.toggleStyle(.switch).controlSize(.small)
    }
    private var history: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if model.history.isEmpty { Text("기록이 없습니다.") }
                ForEach(Array(model.history.enumerated()), id: \.offset) { _, row in
                    HStack {
                        if let stamp = row.split(separator: " ").first, let d = ISO8601DateFormatter().date(from: String(stamp)) {
                            Text(d.formatted(date: .abbreviated, time: .standard)).foregroundStyle(.secondary).monospacedDigit()
                        }
                        Spacer()
                        Text(String(row.dropFirst(22)))
                    }.font(.caption)
                }
            }.frame(maxWidth: .infinity)
        }
    }
}

extension Text {
    func hint() -> some View {
        self.font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).lineSpacing(2)
    }
}

private struct ConnectionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration)
    }

    private struct Face: View {
        let configuration: ButtonStyle.Configuration
        @Environment(\.colorScheme) private var scheme
        @State private var hovered = false

        var body: some View {
            let destructive = configuration.role == .destructive
            let red = scheme == .dark
                ? Color(red: 1, green: 0.47, blue: 0.45)
                : Color(red: 0.73, green: 0.11, blue: 0.10)
            let base = destructive ? Color.red : Color.primary
            let idle = destructive || scheme == .dark ? 0.115 : 0.075
            let opacity = configuration.isPressed ? 0.25 : (hovered ? idle + 0.06 : idle)
            let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
            configuration.label
                .labelStyle(.titleAndIcon)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
                .foregroundStyle(destructive ? red : Color.primary)
                .frame(maxWidth: .infinity, minHeight: 34, maxHeight: 34)
                .background(base.opacity(opacity), in: shape)
                .overlay(shape.strokeBorder(base.opacity(hovered ? 0.16 : 0), lineWidth: 1))
                .contentShape(shape)
                .onHover { hovered = $0 }
                .animation(.easeOut(duration: 0.12), value: hovered)
        }
    }
}
