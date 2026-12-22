import AppKit
import Foundation
let side = 1024
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
let context = NSGraphicsContext(bitmapImageRep: bitmap)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = context
context.shouldAntialias = true
let cg = context.cgContext
cg.clear(CGRect(x: 0, y: 0, width: side, height: side))
let plate = NSBezierPath(roundedRect: NSRect(x: 88, y: 88, width: 848, height: 848), xRadius: 190, yRadius: 190)
NSGradient(starting: NSColor(calibratedRed: 0.07, green: 0.12, blue: 0.24, alpha: 1), ending: NSColor(calibratedRed: 0.15, green: 0.26, blue: 0.42, alpha: 1))!.draw(in: plate, angle: 90)
cg.setStrokeColor(NSColor.white.withAlphaComponent(0.13).cgColor)
cg.setLineWidth(4)
cg.addPath(plate.cgPath)
cg.strokePath()
cg.setLineCap(.round)
cg.setLineWidth(38)
func arc(_ start: CGFloat, _ end: CGFloat, _ color: NSColor) {
cg.setStrokeColor(color.cgColor)
cg.beginPath()
cg.addArc(center: CGPoint(x: 512, y: 512), radius: 288, startAngle: start * .pi / 180, endAngle: end * .pi / 180, clockwise: false)
cg.strokePath()
}
arc(40, 140, NSColor(calibratedRed: 0.29, green: 0.85, blue: 0.65, alpha: 1))
arc(148, 220, NSColor(calibratedRed: 0.98, green: 0.76, blue: 0.30, alpha: 1))
arc(228, 282, NSColor(calibratedRed: 0.96, green: 0.40, blue: 0.40, alpha: 1))
arc(290, 392, NSColor.white.withAlphaComponent(0.14))
let bars: [(CGFloat, CGFloat, NSColor)] = [(374, 168, NSColor(calibratedRed: 0.43, green: 0.71, blue: 0.96, alpha: 1)), (482, 260, NSColor(calibratedRed: 0.35, green: 0.81, blue: 0.87, alpha: 1)), (590, 352, NSColor(calibratedRed: 0.49, green: 0.92, blue: 0.73, alpha: 1))]
for (x, height, color) in bars {
color.setFill()
NSBezierPath(roundedRect: NSRect(x: x, y: 332, width: 70, height: height), xRadius: 32, yRadius: 32).fill()
}
NSGraphicsContext.restoreGraphicsState()
let data = bitmap.representation(using: .png, properties: [:])!
try data.write(to: URL(fileURLWithPath: NSHomeDirectory() + "/Desktop/AI Usage Tracker/Design/Icon1024.png"))
