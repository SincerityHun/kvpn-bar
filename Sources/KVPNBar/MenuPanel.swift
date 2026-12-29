import AppKit
import SwiftUI
import KVPNCore

/// A status item can appear on more than one screen. Only the clicked display's
/// visible frame is available to the panel, even when two desktops touch.
@MainActor
final class MenuPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    private let model: Dashboard
    private weak var button: NSStatusBarButton?
    private let host: NSHostingView<MenuSurface>

    init(model: Dashboard) {
        self.model = model
        host = NSHostingView(rootView: MenuSurface(model: model, pointerX: 0))
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .popUpMenu
        hidesOnDeactivate = false
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient]
        animationBehavior = .none
        host.sizingOptions = []
        contentView = host
    }

    func present(under button: NSStatusBarButton, click: NSPoint?) {
        guard let window = button.window else { return }
        let anchor = window.convertToScreen(button.convert(button.bounds, to: nil))
        let clicked = click.flatMap { point in NSScreen.screens.first { $0.frame.contains(point) } }
        guard let screen = clicked ?? window.screen ?? NSScreen.main else { return }
        // On a mirrored status bar the button window may still belong to the primary screen.
        let local = screen.frame.contains(NSPoint(x: anchor.midX, y: anchor.midY))
        let x = local ? anchor.midX : (click?.x ?? screen.visibleFrame.midX)
        let bottom = local ? anchor.minY : screen.frame.maxY - max(screen.safeAreaInsets.top, anchor.height)
        let placement = MenuPlacement(visible: screen.visibleFrame, anchorX: x, menuBottom: bottom)
        self.button = button
        host.rootView = MenuSurface(model: model, pointerX: placement.pointerX)
        // The small arrow occupies the gap, not the usable content area.
        var rect = placement.frame
        rect.size.height += MenuSurface.tip
        setFrame(rect, display: false)
        button.highlight(true)
        makeKeyAndOrderFront(nil)
    }

    func dismiss() {
        button?.highlight(false)
        orderOut(nil)
    }

    override func cancelOperation(_ sender: Any?) { dismiss() }
    override func resignKey() {
        super.resignKey()
        if isVisible { dismiss() }
    }
}

private struct MenuSurface: View {
    static let tip: CGFloat = 6
    let model: Dashboard
    let pointerX: CGFloat
    var body: some View {
        let outline = MenuOutline(pointerX: pointerX)
        Panel(model: model)
            .padding(.top, Self.tip)
            .background(.regularMaterial, in: outline)
            .overlay(outline.stroke(Color.primary.opacity(0.15), lineWidth: 1).allowsHitTesting(false))
    }
}

private struct MenuOutline: Shape {
    let pointerX: CGFloat
    func path(in rect: CGRect) -> Path {
        let y = MenuSurface.tip
        let r: CGFloat = 19
        var p = Path()
        p.move(to: CGPoint(x: r, y: y))
        p.addLine(to: CGPoint(x: pointerX - 7, y: y))
        p.addLine(to: CGPoint(x: pointerX - 1, y: 1))
        p.addQuadCurve(to: CGPoint(x: pointerX + 1, y: 1), control: CGPoint(x: pointerX, y: 0))
        p.addLine(to: CGPoint(x: pointerX + 7, y: y))
        let corners = [CGPoint(x: rect.maxX, y: y), CGPoint(x: rect.maxX, y: rect.maxY),
                       CGPoint(x: 0, y: rect.maxY), CGPoint(x: 0, y: y)]
        for index in corners.indices {
            p.addArc(tangent1End: corners[index], tangent2End: corners[(index + 1) % 4], radius: r)
        }
        p.closeSubpath()
        return p
    }
}
