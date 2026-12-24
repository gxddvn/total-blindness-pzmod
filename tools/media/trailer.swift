// Builds the release trailer with the Mac's own AVFoundation (no ffmpeg; owner's choice, 2026-12-21).
// The clips (docs/release-media.md, cut from the director's takes) are trimmed and joined with short dips to black,
// their game sound kept with the same ramps; captions and black masks (over debug text) lie over the picture; the
// icon and a subtitle end it. Music, if the spec names any, plays under the game's sound at the levels given there.
// What goes where is in trailer.json; paths in it are relative to the clips folder, the icon to the repository.
//
// usage: swiftc -O tools/media/trailer.swift -o /tmp/tb-trailer
//        /tmp/tb-trailer tools/media/trailer.json <clips folder> <out.mp4>
import AVFoundation
import AppKit
import Foundation

struct Caption: Decodable { let text: String; let from: Double; let to: Double }
struct Clip: Decodable {
    let file: String
    let start: Double
    let end: Double
    let fadeIn: Double?
    let fadeOut: Double?
    let caption: Caption?
    let gain: Double? // dB, for the clip's own sound
    let masks: [[Double]]? // x, y, width, height in pixels from the top left, black over the whole clip
}
struct Title: Decodable {
    let duration: Double
    let icon: String // the icon already carries the mod's name, so the card adds only the subtitle under it
    let size: Double
    let subtitle: String
    let credit: String? // small, at the bottom of the card
}
struct Music: Decodable {
    let file: String
    let from: Double // the second of the track it starts with
    let at: Double // the second of the trailer it comes in at
    let levels: [[Double]] // [second of the trailer, dB], in order; the level glides from one to the next
}
struct Spec: Decodable {
    let width: Int
    let height: Int
    let fps: Int
    let fade: Double
    let captionFont: String
    let clips: [Clip]
    let title: Title
    let music: Music?
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write((message + "\n").data(using: .utf8)!)
    exit(1)
}

let args = CommandLine.arguments
guard args.count == 4 else { fail("usage: trailer <spec.json> <clips folder> <out.mp4>") }
let specURL = URL(fileURLWithPath: args[1])
let repo = specURL.deletingLastPathComponent().appendingPathComponent("../..").standardized
let clipsDir = URL(fileURLWithPath: args[2])
let out = URL(fileURLWithPath: args[3])
let spec: Spec
do { spec = try JSONDecoder().decode(Spec.self, from: Data(contentsOf: specURL)) } catch { fail("spec: \(error)") }
try? FileManager.default.removeItem(at: out)

func time(_ seconds: Double) -> CMTime { CMTime(seconds: seconds, preferredTimescale: 600) }
let W = CGFloat(spec.width), H = CGFloat(spec.height)

// Picture and sound ---------------------------------------------------------------------------------------------
let composition = AVMutableComposition()
guard let video = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
      let audio = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
else { fail("no composition tracks") }
let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: video)
let volume = AVMutableAudioMixInputParameters(track: audio)
var starts: [Double] = []
var cursor = 0.0
for clip in spec.clips {
    let asset = AVURLAsset(url: clipsDir.appendingPathComponent(clip.file))
    guard let source = asset.tracks(withMediaType: .video).first else { fail("no picture in \(clip.file)") }
    let range = CMTimeRange(start: time(clip.start), end: time(clip.end))
    let at = time(cursor)
    do {
        try video.insertTimeRange(range, of: source, at: at)
        if let sound = asset.tracks(withMediaType: .audio).first {
            try audio.insertTimeRange(range, of: sound, at: at)
        } else {
            audio.insertEmptyTimeRange(CMTimeRange(start: at, duration: range.duration))
        }
    } catch { fail("\(clip.file): \(error)") }
    let scale = W / source.naturalSize.width
    layer.setTransform(source.preferredTransform.concatenating(CGAffineTransform(scaleX: scale, y: scale)), at: at)
    let length = clip.end - clip.start
    let fadeIn = clip.fadeIn ?? spec.fade, fadeOut = clip.fadeOut ?? spec.fade
    let loud = Float(pow(10, (clip.gain ?? 0) / 20))
    volume.setVolume(loud, at: at)
    if fadeIn > 0 {
        let ramp = CMTimeRange(start: at, duration: time(fadeIn))
        layer.setOpacityRamp(fromStartOpacity: 0, toEndOpacity: 1, timeRange: ramp)
        volume.setVolumeRamp(fromStartVolume: 0, toEndVolume: loud, timeRange: ramp)
    }
    if fadeOut > 0 {
        let ramp = CMTimeRange(start: time(cursor + length - fadeOut), duration: time(fadeOut))
        layer.setOpacityRamp(fromStartOpacity: 1, toEndOpacity: 0, timeRange: ramp)
        volume.setVolumeRamp(fromStartVolume: loud, toEndVolume: 0, timeRange: ramp)
    }
    starts.append(cursor)
    cursor += length
}
let titleStart = cursor
video.insertEmptyTimeRange(CMTimeRange(start: time(titleStart), duration: time(spec.title.duration)))
audio.insertEmptyTimeRange(CMTimeRange(start: time(titleStart), duration: time(spec.title.duration)))
layer.setOpacity(0, at: time(titleStart))
let total = titleStart + spec.title.duration

// Music -----------------------------------------------------------------------------------------------------------
var sounds = [volume]
if let music = spec.music {
    let asset = AVURLAsset(url: clipsDir.appendingPathComponent(music.file))
    guard let source = asset.tracks(withMediaType: .audio).first,
          let track = composition.addMutableTrack(withMediaType: .audio,
                                                  preferredTrackID: kCMPersistentTrackID_Invalid)
    else { fail("no music in \(music.file)") }
    let range = CMTimeRange(start: time(music.from), duration: time(total - music.at))
    guard range.end <= asset.duration else { fail("\(music.file) is too short") }
    do { try track.insertTimeRange(range, of: source, at: time(music.at)) } catch { fail("\(music.file): \(error)") }
    let level = AVMutableAudioMixInputParameters(track: track)
    func gain(_ decibels: Double) -> Float { Float(pow(10, decibels / 20)) }
    level.setVolume(0, at: .zero)
    for (a, b) in zip(music.levels, music.levels.dropFirst()) {
        level.setVolumeRamp(fromStartVolume: gain(a[1]), toEndVolume: gain(b[1]),
                            timeRange: CMTimeRange(start: time(a[0]), end: time(b[0])))
    }
    sounds.append(level)
}

// Overlays (Core Animation; macOS layers count y from the bottom) ---------------------------------------------------
let parent = CALayer()
parent.frame = CGRect(x: 0, y: 0, width: W, height: H)
parent.backgroundColor = CGColor(gray: 0, alpha: 1)
let picture = CALayer()
picture.frame = parent.frame
parent.addSublayer(picture)

func show(_ overlay: CALayer, from: Double, to: Double, fade: Double) {
    overlay.opacity = 0
    let length = to - from, f = min(max(fade, 0.001), length / 2)
    let animation = CAKeyframeAnimation(keyPath: "opacity")
    animation.values = [0, 1, 1, 0]
    animation.keyTimes = [0, NSNumber(value: f / length), NSNumber(value: 1 - f / length), 1]
    animation.beginTime = from == 0 ? AVCoreAnimationBeginTimeAtZero : from
    animation.duration = length
    animation.isRemovedOnCompletion = false
    animation.fillMode = .forwards
    overlay.add(animation, forKey: nil)
    parent.addSublayer(overlay)
}

// Text is drawn into a picture first: a CATextLayer stays empty when AVFoundation renders offline on macOS.
func text(_ string: String, font: String, size: CGFloat, grey: CGFloat, bottom: CGFloat) -> CALayer {
    let face = NSFont(name: font, size: size) ?? NSFont.boldSystemFont(ofSize: size)
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black
    shadow.shadowBlurRadius = size * 0.2
    shadow.shadowOffset = .zero
    let words = NSAttributedString(string: string, attributes: [
        .font: face, .foregroundColor: NSColor(white: grey, alpha: 1), .kern: size * 0.03, .shadow: shadow])
    let box = CGSize(width: W, height: (size * 1.6).rounded())
    guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(box.width), pixelsHigh: Int(box.height),
                                        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
          let context = NSGraphicsContext(bitmapImageRep: bitmap)
    else { fail("no bitmap for \(string)") }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    let width = words.size().width
    words.draw(at: NSPoint(x: (box.width - width) / 2, y: (box.height - words.size().height) / 2))
    NSGraphicsContext.restoreGraphicsState()
    let overlay = CALayer()
    overlay.contents = bitmap.cgImage
    overlay.frame = CGRect(x: 0, y: bottom, width: box.width, height: box.height)
    return overlay
}

for (i, clip) in spec.clips.enumerated() {
    let start = starts[i], end = start + clip.end - clip.start
    for mask in clip.masks ?? [] {
        let box = CALayer()
        box.backgroundColor = CGColor(gray: 0, alpha: 1)
        box.frame = CGRect(x: mask[0], y: Double(H) - mask[1] - mask[3], width: mask[2], height: mask[3])
        show(box, from: start, to: end, fade: 0)
    }
    if let caption = clip.caption {
        show(text(caption.text, font: spec.captionFont, size: 64, grey: 1, bottom: 110),
             from: start + caption.from, to: start + caption.to, fade: 0.4)
    }
}

let card = spec.title
guard let icon = NSImage(contentsOf: repo.appendingPathComponent(card.icon)),
      let iconImage = icon.cgImage(forProposedRect: nil, context: nil, hints: nil)
else { fail("no icon at \(card.icon)") }
let iconSide = CGFloat(card.size), iconBottom = H - 140 - iconSide
let iconLayer = CALayer()
iconLayer.contents = iconImage
iconLayer.frame = CGRect(x: (W - iconSide) / 2, y: iconBottom, width: iconSide, height: iconSide)
show(iconLayer, from: titleStart, to: total, fade: 0.6)
show(text(card.subtitle, font: spec.captionFont, size: 40, grey: 0.7, bottom: iconBottom - 100), from: titleStart,
     to: total, fade: 0.6)
if let credit = card.credit {
    show(text(credit, font: spec.captionFont, size: 26, grey: 0.5, bottom: 70), from: titleStart, to: total, fade: 0.6)
}

// Export ---------------------------------------------------------------------------------------------------------
let instruction = AVMutableVideoCompositionInstruction()
instruction.timeRange = CMTimeRange(start: .zero, duration: time(total))
instruction.backgroundColor = CGColor(gray: 0, alpha: 1)
instruction.layerInstructions = [layer]
let videoComposition = AVMutableVideoComposition()
videoComposition.renderSize = CGSize(width: W, height: H)
videoComposition.frameDuration = CMTime(value: 1, timescale: CMTimeScale(spec.fps))
videoComposition.instructions = [instruction]
videoComposition.animationTool = AVVideoCompositionCoreAnimationTool(postProcessingAsVideoLayer: picture, in: parent)
let mix = AVMutableAudioMix()
mix.inputParameters = sounds

guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality)
else { fail("no export session") }
export.videoComposition = videoComposition
export.audioMix = mix
export.outputURL = out
export.outputFileType = .mp4
export.timeRange = CMTimeRange(start: .zero, duration: time(total))
CATransaction.flush()
let done = DispatchSemaphore(value: 0)
export.exportAsynchronously { done.signal() }
done.wait()
if export.status == .completed {
    print(String(format: "ok %@ (%.1f s)", out.path, total))
} else {
    fail("export failed: \(String(describing: export.error))")
}
