// Builds the trailer's YouTube cover (1280x720) with the Mac's own AppKit: a game shot on the right, fading into
// black on the left, where the eye of the icon and the mod's name stand. YouTube puts the video's length over the
// bottom right corner, so nothing important lies there.
//
// usage: swiftc -O tools/media/thumbnail.swift -o /tmp/tb-thumbnail
//        /tmp/tb-thumbnail docs/media/screenshots/s3-zombies.png docs/art/icon-master-2048.png <out.png>
import AppKit

func fail(_ message: String) -> Never {
    FileHandle.standardError.write((message + "\n").data(using: .utf8)!)
    exit(1)
}

func canvas(_ width: Int, _ height: Int) -> CGContext {
    CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
              space: CGColorSpace(name: CGColorSpace.sRGB)!,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

func load(_ path: String) -> CGImage {
    guard let image = NSImage(contentsOfFile: path)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
    else { fail("no picture at \(path)") }
    return image
}

let args = CommandLine.arguments
guard args.count == 4 else { fail("usage: thumbnail <game shot 1920x1080> <icon master> <out.png>") }
let W = 1280, H = 720

// The eye alone: the icon also holds a room, two figures and the title, all of them dim grey, dark red or below. ---
func eye(_ path: String) -> CGImage {
    let icon = load(path), side = icon.width, high = Int(Double(side) * 0.63)
    let context = canvas(side, high)
    context.draw(icon, in: CGRect(x: 0, y: high - side, width: side, height: side))
    let bytes = context.data!.bindMemory(to: UInt8.self, capacity: side * high * 4)
    for y in 0..<high {
        for x in 0..<side {
            let p = bytes + (y * side + x) * 4, u = Double(x) / Double(side), v = Double(y) / Double(side)
            let r = Double(p[0]), g = Double(p[1]), b = Double(p[2])
            if u > 0.4 && u < 0.6 && v > 0.17 && v < 0.375 { continue } // the iris is grey itself
            let zombie = u > 0.665 && v > 0.44
            if max(r, g, b) - min(r, g, b) > 40 && !zombie { continue } // the slash and the veins
            let keep = zombie ? 0 : min(max((g - 130) / 90, 0), 1)
            for i in 0..<3 { p[i] = UInt8(236 * keep) }
        }
    }
    return context.makeImage()!
}

let out = canvas(W, H)
out.setFillColor(CGColor(gray: 0, alpha: 1))
out.fill(CGRect(x: 0, y: 0, width: W, height: H))
out.interpolationQuality = .high

// The game shot, its part with the player and the zombies ---------------------------------------------------------
let left = 500, shot = load(args[1])
guard let part = shot.cropping(to: CGRect(x: 810, y: 0, width: W - left, height: H)) else { fail("shot too small") }
out.draw(part, in: CGRect(x: left, y: 0, width: W - left, height: H))
let fade = CGGradient(colorsSpace: nil, colors: [CGColor(gray: 0, alpha: 1), CGColor(gray: 0, alpha: 0)] as CFArray,
                      locations: [0, 1])!
out.drawLinearGradient(fade, start: CGPoint(x: 565, y: 0), end: CGPoint(x: 640, y: 0),
                       options: .drawsBeforeStartLocation)

// The eye and the words -------------------------------------------------------------------------------------------
let mark = eye(args[2]), markWidth = 640.0
let markHeight = markWidth * Double(mark.height) / Double(mark.width)
out.setBlendMode(.lighten)
out.draw(mark, in: CGRect(x: 306 - markWidth / 2, y: Double(H) + 26 - markHeight, width: markWidth, height: markHeight))
out.setBlendMode(.normal)

NSGraphicsContext.current = NSGraphicsContext(cgContext: out, flipped: false)
func write(_ string: String, font: String, width: Double, baseline: Double, grey: CGFloat) {
    func words(_ size: CGFloat) -> NSAttributedString {
        NSAttributedString(string: string, attributes: [.font: NSFont(name: font, size: size)
            ?? NSFont.boldSystemFont(ofSize: size), .foregroundColor: NSColor(white: grey, alpha: 1)])
    }
    let size = 100 * CGFloat(width) / words(100).size().width, line = words(size)
    let face = NSFont(name: font, size: size) ?? NSFont.boldSystemFont(ofSize: size)
    line.draw(at: NSPoint(x: 306 - line.size().width / 2, y: CGFloat(baseline) + face.descender))
}
write("TOTAL", font: "Arial-Black", width: 400, baseline: 218, grey: 0.93)
write("BLINDNESS", font: "Arial-Black", width: 520, baseline: 124, grey: 0.93)
write("Project Zomboid mod  ·  Build 42", font: "AvenirNext-DemiBold", width: 500, baseline: 62, grey: 0.7)

guard let image = out.makeImage(),
      let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
else { fail("no picture made") }
do { try png.write(to: URL(fileURLWithPath: args[3])) } catch { fail("\(error)") }
print("ok \(args[3]) \(W)×\(H), \(png.count / 1024) KB")
