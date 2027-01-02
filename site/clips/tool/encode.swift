// encode <in.mp4> <out.mp4> <poster.jpg> <x,y,width,height> <pace> <width> <kilobits per second> <poster second>
// pace is a list of start,end,speed joined with ";". Times are seconds in the recording, and the rest is left out.
// The second list is the part of the window to keep, in points. Crops, changes the pace, scales and compresses. Prints the size and length as JSON.
import AVFoundation
import AppKit

let a = CommandLine.arguments
let pace = a[5].split(separator: ";").map { $0.split(separator: ",").map { Double($0)! } }
let keep = a[4].split(separator: ",").map { Double($0)! * 2 }, width = Double(a[6])!, rate = Int(a[7])! * 1000, still = Double(a[8])!
let source = AVURLAsset(url: URL(fileURLWithPath: a[1]))
let track = try await source.loadTracks(withMediaType: .video)[0]
let length = try await source.load(.duration)
let movie = AVMutableComposition()
let copy = movie.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
for part in pace {
    let from = CMTime(seconds: part[0], preferredTimescale: 6000)
    let range = CMTimeRange(start: from, end: min(length, CMTime(seconds: part[1], preferredTimescale: 6000)))
    guard range.duration > .zero else { continue }
    let at = copy.timeRange.end.isNumeric ? copy.timeRange.end : .zero
    try copy.insertTimeRange(range, of: track, at: at)
    copy.scaleTimeRange(
        CMTimeRange(start: at, duration: range.duration), toDuration: CMTimeMultiplyByFloat64(range.duration, multiplier: 1 / part[2]))
}

let scale = width / keep[2]
let shape = CGSize(width: width, height: (keep[3] * scale / 2).rounded() * 2)
let place = AVMutableVideoCompositionLayerInstruction(assetTrack: copy)
place.setTransform(CGAffineTransform(translationX: -keep[0], y: -keep[1]).concatenating(.init(scaleX: scale, y: scale)), at: .zero)
let whole = AVMutableVideoCompositionInstruction()
whole.timeRange = CMTimeRange(start: .zero, duration: movie.duration)
whole.layerInstructions = [place]
let layout = AVMutableVideoComposition()
layout.instructions = [whole]
layout.renderSize = shape
layout.frameDuration = CMTime(value: 1, timescale: 30)

let reader = try AVAssetReader(asset: movie)
let frames = AVAssetReaderVideoCompositionOutput(
    videoTracks: [copy], videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
frames.videoComposition = layout
reader.add(frames)
try? FileManager.default.removeItem(atPath: a[2])
let writer = try AVAssetWriter(outputURL: URL(fileURLWithPath: a[2]), fileType: .mp4)
writer.shouldOptimizeForNetworkUse = true
let input = AVAssetWriterInput(
    mediaType: .video,
    outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: shape.width, AVVideoHeightKey: shape.height,
        AVVideoColorPropertiesKey: [
            AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
            AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2, AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
        ],
        AVVideoCompressionPropertiesKey: [
            AVVideoAverageBitRateKey: rate, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
            AVVideoMaxKeyFrameIntervalKey: 120, AVVideoExpectedSourceFrameRateKey: 30,
        ],
    ])
writer.add(input)
reader.startReading()
writer.startWriting()
writer.startSession(atSourceTime: .zero)
while let frame = frames.copyNextSampleBuffer() {
    while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(5)) }
    input.append(frame)
}
input.markAsFinished()
await writer.finishWriting()
guard writer.status == .completed, reader.status == .completed else {
    print("encoding failed: \(String(describing: writer.error ?? reader.error))")
    exit(1)
}
let pictures = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: a[2])))
pictures.requestedTimeToleranceBefore = .zero
let seconds = movie.duration.seconds
let moment = CMTime(seconds: min(still < 0 ? seconds - 0.1 : still, seconds - 0.1), preferredTimescale: 600)
let poster = NSBitmapImageRep(cgImage: try await pictures.image(at: moment).image)
try poster.representation(using: .jpeg, properties: [.compressionFactor: 0.8])!.write(to: URL(fileURLWithPath: a[3]))
print("{\"width\":\(Int(shape.width)),\"height\":\(Int(shape.height)),\"seconds\":\((seconds * 10).rounded() / 10)}")
