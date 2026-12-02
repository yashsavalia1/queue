import AppKit

// Renders the 1024px app icon: indigo squircle with three queue rows, the top one "in progress".
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let body = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowOffset = NSSize(width: 0, height: -10)
shadow.shadowBlurRadius = 28
shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
shadow.set()
NSColor(srgbRed: 0.33, green: 0.36, blue: 0.80, alpha: 1).setFill()
body.fill()
NSGraphicsContext.restoreGraphicsState()
NSGradient(starting: NSColor(srgbRed: 0.47, green: 0.51, blue: 0.94, alpha: 1),
           ending: NSColor(srgbRed: 0.28, green: 0.30, blue: 0.72, alpha: 1))!.draw(in: body, angle: -90)

for (y, alpha) in [(604.0, 1.0), (460.0, 0.55), (316.0, 0.3)] {
    NSColor.white.withAlphaComponent(alpha).setFill()
    NSBezierPath(roundedRect: NSRect(x: 212, y: y, width: 600, height: 104), xRadius: 52, yRadius: 52).fill()
}

let indigo = NSColor(srgbRed: 0.37, green: 0.42, blue: 0.82, alpha: 1)
let center = NSPoint(x: 278, y: 656)
let ring = NSBezierPath(ovalIn: NSRect(x: center.x - 26, y: center.y - 26, width: 52, height: 52))
ring.lineWidth = 11
indigo.setStroke()
ring.stroke()
let half = NSBezierPath()
half.move(to: center)
half.appendArc(withCenter: center, radius: 13, startAngle: 90, endAngle: -90, clockwise: true)
half.close()
indigo.setFill()
half.fill()

NSGraphicsContext.current = nil
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
