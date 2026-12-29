import CoreGraphics

/// Coordinates are global AppKit points. A second display can be above or below zero.
public struct MenuPlacement {
    public static let size = CGSize(width: 336, height: 400)
    public static let gap: CGFloat = 8
    public let frame: CGRect
    public let pointerX: CGFloat

    public init(visible: CGRect, anchorX: CGFloat, menuBottom: CGFloat) {
        let inset = Self.gap
        let bounds = visible.insetBy(dx: inset, dy: inset)
        let width = min(bounds.width, Self.size.width)
        let top = max(bounds.minY, min(bounds.maxY, menuBottom - inset))
        let height = min(Self.size.height, top - bounds.minY)
        let x = min(max((anchorX - width / 2).rounded(), bounds.minX), bounds.maxX - width)
        frame = CGRect(x: x, y: top - height, width: width, height: height)
        pointerX = min(max(anchorX - x, 27), width - 27)
    }
}
