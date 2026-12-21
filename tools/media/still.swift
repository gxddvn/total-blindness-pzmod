// Takes one exact frame of a recording as a PNG screenshot, with the Mac's own AVFoundation (no ffmpeg; owner's
// choice, 2026-12-21). Black boxes go over debug text first (the game's FPS counter in the top-left corner, debug
// lines in the inventory), then the frame is cropped. The screenshots and their numbers are in
// docs/release-media.md.
//
// usage: swiftc -O tools/media/still.swift -o /tmp/tb-still
//        /tmp/tb-still <in.mp4> <out.png> <t_s> [--black x,y,w,h]... [--crop x,y,w,h]
import AVFoundation
import AppKit

func fail(_ message: String) -> Never {
    FileHandle.standardError.write((message + "\n").data(using: .utf8)!)
    exit(1)
}

let a = CommandLine.arguments
guard a.count >= 4, let at = Double(a[3]) else {
    fail("usage: still <in.mp4> <out.png> <t_s> [--black x,y,w,h]... [--crop x,y,w,h]")
}
func box(_ text: String) -> CGRect {
    let n = text.split(separator: ",").compactMap { Double($0) }
    guard n.count == 4 else { fail("a box is x,y,w,h: \(text)") }
    return CGRect(x: n[0], y: n[1], width: n[2], height: n[3])
}
var blacks: [CGRect] = []
var crop: CGRect?
var i = 4
while i + 1 < a.count {
    switch a[i] {
    case "--black": blacks.append(box(a[i + 1]))
    case "--crop": crop = box(a[i + 1])
    default: fail("unknown option \(a[i])")
    }
    i += 2
}

let generator = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: a[1])))
generator.requestedTimeToleranceBefore = .zero
generator.requestedTimeToleranceAfter = .zero
guard let frame = try? generator.copyCGImage(at: CMTime(seconds: at, preferredTimescale: 600), actualTime: nil)
else { fail("no frame at \(at) s in \(a[1])") }
guard let context = CGContext(data: nil, width: frame.width, height: frame.height, bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpaceCreateDeviceRGB(),
                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { fail("no context") }
let height = CGFloat(frame.height)
context.draw(frame, in: CGRect(x: 0, y: 0, width: frame.width, height: frame.height))
context.setFillColor(CGColor(gray: 0, alpha: 1))
for b in blacks { // boxes count y from the top, the context from the bottom
    context.fill(CGRect(x: b.minX, y: height - b.maxY, width: b.width, height: b.height))
}
guard var image = context.makeImage() else { fail("no image") }
if let c = crop {
    guard let cropped = image.cropping(to: c) else { fail("the crop is outside the frame") }
    image = cropped
}
guard let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { fail("no png") }
do { try png.write(to: URL(fileURLWithPath: a[2])) } catch { fail("\(error)") }
print("ok \(a[2]) \(image.width)×\(image.height)")
