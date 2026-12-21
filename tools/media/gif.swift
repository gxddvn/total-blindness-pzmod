// Turns a stretch of a recording into a looping GIF for the README, with the Mac's own AVFoundation and ImageIO
// (no ffmpeg; owner's choice, 2026-12-21). The README's three GIFs and their numbers are in docs/release-media.md.
//
// usage: swiftc -O tools/media/gif.swift -o /tmp/tb-gif
//        /tmp/tb-gif <in.mp4> <out.gif> <start_s> <end_s> <fps> <width> [<crop x> <crop y> <crop w> <crop h>]
import AVFoundation
import Foundation
import ImageIO
import UniformTypeIdentifiers

let a = CommandLine.arguments
guard a.count == 7 || a.count == 11 else {
    let usage = "usage: gif <in> <out.gif> <start> <end> <fps> <width> [x y w h]\n"
    FileHandle.standardError.write(usage.data(using: .utf8)!)
    exit(1)
}
let start = Double(a[3])!, end = Double(a[4])!, fps = Double(a[5])!, width = Int(a[6])!
let generator = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: a[1])))
generator.requestedTimeToleranceBefore = .zero
generator.requestedTimeToleranceAfter = .zero
let count = Int(((end - start) * fps).rounded())
let out = URL(fileURLWithPath: a[2])
guard let gif = CGImageDestinationCreateWithURL(out as CFURL, UTType.gif.identifier as CFString, count, nil) else {
    exit(1)
}
CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
let delay = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFUnclampedDelayTime: 1 / fps,
                                              kCGImagePropertyGIFDelayTime: 1 / fps]] as CFDictionary
for i in 0..<count {
    let at = CMTime(seconds: start + Double(i) / fps, preferredTimescale: 600)
    guard var frame = try? generator.copyCGImage(at: at, actualTime: nil) else { continue }
    if a.count == 11, let crop = frame.cropping(to: CGRect(x: Double(a[7])!, y: Double(a[8])!,
                                                         width: Double(a[9])!, height: Double(a[10])!)) {
        frame = crop
    }
    let height = Int((Double(width) * Double(frame.height) / Double(frame.width)).rounded())
    guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { exit(1) }
    context.interpolationQuality = .high
    context.draw(frame, in: CGRect(x: 0, y: 0, width: width, height: height))
    CGImageDestinationAddImage(gif, context.makeImage()!, delay)
}
if CGImageDestinationFinalize(gif) { print("ok", a[2], count, "frames") } else { print("FAILED", a[2]); exit(1) }
