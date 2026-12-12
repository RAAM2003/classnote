import AppKit
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let background = NSColor(calibratedRed: 23/255, green: 59/255, blue: 54/255, alpha: 1)
let page = NSColor(calibratedRed: 247/255, green: 248/255, blue: 244/255, alpha: 1)
let lines = NSColor(calibratedRed: 154/255, green: 185/255, blue: 171/255, alpha: 1)
let gold = NSColor(calibratedRed: 242/255, green: 184/255, blue: 75/255, alpha: 1)

func curve(_ path: NSBezierPath, to point: NSPoint, _ c1: NSPoint, _ c2: NSPoint) {
    path.curve(to: point, controlPoint1: c1, controlPoint2: c2)
}

func drawMark() {
    background.setFill()
    NSBezierPath(rect: NSRect(x: 0, y: 0, width: 1024, height: 1024)).fill()

    let left = NSBezierPath()
    left.move(to: NSPoint(x: 495, y: 344))
    curve(left, to: NSPoint(x: 230, y: 380), NSPoint(x: 410, y: 319), NSPoint(x: 315, y: 345))
    left.line(to: NSPoint(x: 230, y: 690))
    curve(left, to: NSPoint(x: 495, y: 672), NSPoint(x: 320, y: 655), NSPoint(x: 415, y: 663))
    left.close()
    page.setFill(); left.fill()

    let right = NSBezierPath()
    right.move(to: NSPoint(x: 529, y: 344))
    curve(right, to: NSPoint(x: 794, y: 380), NSPoint(x: 614, y: 319), NSPoint(x: 709, y: 345))
    right.line(to: NSPoint(x: 794, y: 690))
    curve(right, to: NSPoint(x: 529, y: 672), NSPoint(x: 704, y: 655), NSPoint(x: 609, y: 663))
    right.close()
    page.setFill(); right.fill()

    lines.setStroke()
    let rules = NSBezierPath()
    rules.lineWidth = 13
    rules.lineCapStyle = .round
    for y in [435.0, 500.0, 565.0] {
        rules.move(to: NSPoint(x: 292, y: y))
        curve(rules, to: NSPoint(x: 466, y: y + 17), NSPoint(x: 350, y: y - 18), NSPoint(x: 408, y: y - 21))
        rules.move(to: NSPoint(x: 558, y: y - 17))
        curve(rules, to: NSPoint(x: 732, y: y), NSPoint(x: 616, y: y + 21), NSPoint(x: 674, y: y + 18))
    }
    rules.stroke()

    background.setStroke()
    let spine = NSBezierPath()
    spine.lineWidth = 15
    spine.lineCapStyle = .round
    spine.move(to: NSPoint(x: 512, y: 347)); spine.line(to: NSPoint(x: 512, y: 677)); spine.stroke()

    gold.setFill()
    NSBezierPath(ovalIn: NSRect(x: 674, y: 628, width: 164, height: 164)).fill()
    let check = NSBezierPath()
    check.lineWidth = 19
    check.lineCapStyle = .round
    check.lineJoinStyle = .round
    background.setStroke()
    check.move(to: NSPoint(x: 719, y: 710))
    check.line(to: NSPoint(x: 746, y: 682))
    check.line(to: NSPoint(x: 798, y: 741))
    check.stroke()
}

func png(size: Int, to url: URL) throws {
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ), let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
        throw NSError(domain: "ClassNoteIcon", code: 1)
    }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    context.imageInterpolation = .high
    context.cgContext.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    drawMark()
    context.flushGraphics()
    NSGraphicsContext.restoreGraphicsState()
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard let data = bitmap.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "ClassNoteIcon", code: 2)
    }
    try data.write(to: url)
}

let iosContentsURL = root.appendingPathComponent("ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json")
let iosContents = try JSONSerialization.jsonObject(with: Data(contentsOf: iosContentsURL)) as! [String: Any]
for entry in iosContents["images"] as! [[String: Any]] {
    guard let filename = entry["filename"] as? String,
          let dimensions = entry["size"] as? String,
          let scaleText = entry["scale"] as? String,
          let baseSize = Double(dimensions.components(separatedBy: "x")[0]),
          let scale = Double(scaleText.replacingOccurrences(of: "x", with: "")) else { continue }
    try png(size: Int((baseSize * scale).rounded()), to: iosContentsURL.deletingLastPathComponent().appendingPathComponent(filename))
}

let androidSizes = ["mipmap-mdpi": 48, "mipmap-hdpi": 72, "mipmap-xhdpi": 96, "mipmap-xxhdpi": 144, "mipmap-xxxhdpi": 192]
for (directory, size) in androidSizes {
    try png(size: size, to: root.appendingPathComponent("android/app/src/main/res/\(directory)/ic_launcher.png"))
}

let webIcons: [(String, Int)] = [
    ("web/favicon.png", 32),
    ("web/icons/Icon-192.png", 192),
    ("web/icons/Icon-512.png", 512),
    ("web/icons/Icon-maskable-192.png", 192),
    ("web/icons/Icon-maskable-512.png", 512),
]
for (path, size) in webIcons { try png(size: size, to: root.appendingPathComponent(path)) }
