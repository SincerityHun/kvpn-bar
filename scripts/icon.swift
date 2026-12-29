import AppKit

let dir = URL(fileURLWithPath: CommandLine.arguments[1])
for points in [16,32,128,256,512] {
    for factor in [1,2] {
        let n = points * factor
        let bmp = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bmp)
        let t = NSAffineTransform()
        t.scale(by: CGFloat(n)/100)
        t.concat()
        let box = NSBezierPath(roundedRect: NSRect(x: 6, y: 6, width: 88, height: 88), xRadius: 20, yRadius: 20)
        NSGradient(starting: NSColor(srgbRed: 0.06, green: 0.5, blue: 0.96, alpha: 1),
                   ending: NSColor(srgbRed: 0.04, green: 0.13, blue: 0.38, alpha: 1))!.draw(in: box, angle: -65)
        let path = NSBezierPath()
        path.move(to: .init(x: 50, y: 80))
        path.line(to: .init(x: 75, y: 70))
        path.curve(to: .init(x: 50, y: 20), controlPoint1: .init(x: 75,y: 44), controlPoint2: .init(x: 74,y: 33))
        path.curve(to: .init(x: 25, y: 70), controlPoint1: .init(x: 26,y: 33), controlPoint2: .init(x: 25,y: 44))
        path.close()
        NSColor.white.setStroke()
        path.lineWidth = 5
        path.lineJoinStyle = .round
        path.stroke()
        let k = NSBezierPath()
        k.move(to: .init(x: 43,y: 63))
        k.line(to: .init(x: 43,y: 40))
        k.move(to: .init(x: 59,y: 63))
        k.line(to: .init(x: 44,y: 50))
        k.move(to: .init(x: 49,y: 54))
        k.line(to: .init(x: 60,y: 40))
        k.lineCapStyle = .round
        k.lineWidth = 6
        k.stroke()
        NSGraphicsContext.restoreGraphicsState()
        let filename = "icon_\(points)x\(points)" + (factor == 2 ? "@2x" : "") + ".png"
        try bmp.representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(filename))
    }
}
