// Turns the bridge's recording into a film with the Mac's own AVFoundation (no ffmpeg).
//
// usage: encode frames <width> <height> <out.mov>          frames from the standard input, each 8 bytes of time
//                                                          (nanoseconds, little-endian) and the picture (BGRA, bottom up)
//        encode join <pictures.mov> <sound.wav> <sound's delay, seconds> <out.mp4>
import AVFoundation
import Foundation

func fail(_ text: String) -> Never {
    FileHandle.standardError.write((text + "\n").data(using: .utf8)!)
    exit(1)
}

func readFully(_ into: UnsafeMutableRawPointer, _ count: Int) -> Bool {
    var done = 0
    while done < count {
        let n = read(0, into + done, count - done)
        if n <= 0 { return false }
        done += n
    }
    return true
}

func frames(_ width: Int, _ height: Int, _ out: String) {
    let url = URL(fileURLWithPath: out)
    try? FileManager.default.removeItem(at: url)
    guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mov) else { fail("cannot write " + out) }
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
        AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 40_000_000,
                                          AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel],
        AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                                    AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                                    AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2]])
    input.expectsMediaDataInRealTime = true
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height])
    writer.add(input)
    guard writer.startWriting() else { fail("cannot start: \(String(describing: writer.error))") }
    writer.startSession(atSourceTime: .zero)
    let row = width * 4
    let picture = UnsafeMutableRawPointer.allocate(byteCount: row * height, alignment: 16)
    var time: Int64 = 0, first: Int64 = -1, count = 0
    while readFully(&time, 8), readFully(picture, row * height) {
        if first < 0 { first = time }
        while !input.isReadyForMoreMediaData { usleep(500) }
        var made: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &made)
        guard let buffer = made else { fail("no picture buffer") }
        CVPixelBufferLockBaseAddress(buffer, [])
        let base = CVPixelBufferGetBaseAddress(buffer)!, stride = CVPixelBufferGetBytesPerRow(buffer)
        for y in 0..<height { memcpy(base + y * stride, picture + (height - 1 - y) * row, row) }
        CVPixelBufferUnlockBaseAddress(buffer, [])
        adaptor.append(buffer, withPresentationTime: CMTime(value: (time - first) / 1000, timescale: 1_000_000))
        count += 1
    }
    input.markAsFinished()
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    if writer.status != .completed { fail("not written: \(String(describing: writer.error))") }
    print("\(count) frames in \(String(format: "%.2f", Double(time - first) / 1e9)) s")
}

/// The game mixes for six speakers (front left and right, centre, bass, back left and right): two, as AAC.
func stereo(_ sound: String) -> URL {
    let out = URL(fileURLWithPath: sound + ".m4a")
    try? FileManager.default.removeItem(at: out)
    guard let from = try? AVAudioFile(forReading: URL(fileURLWithPath: sound)), from.length > 0 else { fail("no sound") }
    let rate = from.processingFormat.sampleRate, count = AVAudioFrameCount(from.length)
    let all = AVAudioPCMBuffer(pcmFormat: from.processingFormat, frameCapacity: count)!
    let two = AVAudioPCMBuffer(pcmFormat: AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2)!,
                               frameCapacity: count)!
    try! from.read(into: all)
    two.frameLength = all.frameLength
    let channels = Int(from.processingFormat.channelCount), a = all.floatChannelData!
    for side in 0..<2 {
        let mix = two.floatChannelData![side], front = a[min(side, channels - 1)]
        for i in 0..<Int(all.frameLength) {
            mix[i] = channels < 6 ? front[i] : front[i] + 0.707 * (a[2][i] + a[4 + side][i])
        }
    }
    let to = try! AVAudioFile(forWriting: out, settings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: rate,
                                                          AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 192_000])
    try! to.write(from: two)
    return out
}

func join(_ pictures: String, _ sound: String, _ delay: Double, _ out: String) {
    let film = AVMutableComposition()
    let seen = AVURLAsset(url: URL(fileURLWithPath: pictures)), heard = AVURLAsset(url: stereo(sound))
    guard let video = seen.tracks(withMediaType: .video).first else { fail("no pictures") }
    let track = film.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
    try! track.insertTimeRange(CMTimeRange(start: .zero, duration: seen.duration), of: video, at: .zero)
    if let audio = heard.tracks(withMediaType: .audio).first {
        let shift = CMTime(seconds: abs(delay), preferredTimescale: 48000)
        let from = delay < 0 ? shift : .zero, at = delay < 0 ? .zero : shift
        let length = CMTimeMinimum(CMTimeSubtract(heard.duration, from), CMTimeSubtract(seen.duration, at))
        let line = film.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)!
        if length > .zero { try! line.insertTimeRange(CMTimeRange(start: from, duration: length), of: audio, at: at) }
    }
    let url = URL(fileURLWithPath: out)
    try? FileManager.default.removeItem(at: url)
    let export = AVAssetExportSession(asset: film, presetName: AVAssetExportPresetPassthrough)!
    export.outputURL = url
    export.outputFileType = .mp4
    let done = DispatchSemaphore(value: 0)
    export.exportAsynchronously { done.signal() }
    done.wait()
    try? FileManager.default.removeItem(at: heard.url)
    if export.status != .completed { fail("not joined: \(String(describing: export.error))") }
}

let a = CommandLine.arguments
if a.count == 5, a[1] == "frames", let w = Int(a[2]), let h = Int(a[3]) {
    frames(w, h, a[4])
} else if a.count == 6, a[1] == "join", let delay = Double(a[4]) {
    join(a[2], a[3], delay, a[5])
} else {
    fail("usage: encode frames <width> <height> <out.mov> | join <pictures> <sound> <delay> <out.mp4>")
}
