// makeicon: render the placeholder app icon (a gold crown on a dark-purple rounded square) to a 1024px PNG.
// All shapes are drawn here, so the icon carries no third-party artwork.
// The launcher replaces it with the game's own icon once the game is installed.
// Usage: makeicon out.png
import AppKit

let size = 1024.0
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

// Background: macOS-style rounded square (824px content area inside a 1024 canvas)
let bg = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
NSGradient(starting: NSColor(srgbRed: 0.33, green: 0.13, blue: 0.45, alpha: 1),
           ending: NSColor(srgbRed: 0.10, green: 0.04, blue: 0.16, alpha: 1))!.draw(in: bg, angle: -90)

// Crown body: band plus five points (y grows upwards)
let gold = NSGradient(colors: [NSColor(srgbRed: 1.00, green: 0.88, blue: 0.45, alpha: 1),
                               NSColor(srgbRed: 0.93, green: 0.68, blue: 0.18, alpha: 1),
                               NSColor(srgbRed: 0.70, green: 0.45, blue: 0.08, alpha: 1)])!
let crown = NSBezierPath()
crown.move(to: NSPoint(x: 262, y: 330))
crown.line(to: NSPoint(x: 222, y: 640))   // far-left point
crown.line(to: NSPoint(x: 362, y: 500))
crown.line(to: NSPoint(x: 422, y: 690))   // inner-left point
crown.line(to: NSPoint(x: 512, y: 520))
crown.line(to: NSPoint(x: 602, y: 690))   // inner-right point
crown.line(to: NSPoint(x: 662, y: 500))
crown.line(to: NSPoint(x: 802, y: 640))   // far-right point
crown.line(to: NSPoint(x: 762, y: 330))
crown.close()
crown.lineJoinStyle = .round
gold.draw(in: crown, angle: -90)
NSColor(srgbRed: 0.45, green: 0.27, blue: 0.03, alpha: 1).setStroke()
crown.lineWidth = 14
crown.stroke()

// Base band
let band = NSBezierPath(roundedRect: NSRect(x: 252, y: 270, width: 520, height: 92), xRadius: 30, yRadius: 30)
gold.draw(in: band, angle: 90)
band.lineWidth = 14
band.stroke()

// Pearls on the points and gems on the band
func disc(_ x: Double, _ y: Double, _ r: Double, _ c: NSColor) {
    let p = NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
    c.setFill(); p.fill()
    NSColor(srgbRed: 0.45, green: 0.27, blue: 0.03, alpha: 1).setStroke(); p.lineWidth = 10; p.stroke()
}
let pearl = NSColor(srgbRed: 0.98, green: 0.95, blue: 0.88, alpha: 1)
for (x, y) in [(222.0, 655.0), (422, 708), (602, 708), (802, 655)] { disc(x, y, 30, pearl) }
disc(512, 316, 34, NSColor(srgbRed: 0.80, green: 0.10, blue: 0.25, alpha: 1))
disc(372, 316, 24, NSColor(srgbRed: 0.10, green: 0.55, blue: 0.45, alpha: 1))
disc(652, 316, 24, NSColor(srgbRed: 0.10, green: 0.55, blue: 0.45, alpha: 1))

NSGraphicsContext.restoreGraphicsState()
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png"
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
