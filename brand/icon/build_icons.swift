import AppKit
import SwiftUI

// Cuts rendered artwork to the macOS icon shape and writes an iconset and a 1024-pixel PNG.
// Usage: build_icons LARGE.png SMALL.png OUTPUT.iconset OUTPUT-1024.png
let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count == 4, let large = NSImage(contentsOfFile: arguments[0]),
    let small = NSImage(contentsOfFile: arguments[1])
else {
    FileHandle.standardError.write(Data("Usage: build_icons LARGE.png SMALL.png OUTPUT.iconset OUTPUT-1024.png\n".utf8))
    exit(2)
}

// Apple's macOS grid: an 824-point shape centered on a 1024-point canvas.
let canvas = CGRect(x: 0, y: 0, width: 1024, height: 1024)
let shapeFrame = canvas.insetBy(dx: 100, dy: 100)
let shape = RoundedRectangle(cornerRadius: 185.4, style: .continuous).path(in: shapeFrame).cgPath

func render(_ artwork: NSImage, pixels: Int) throws -> Data {
    guard
        let context = CGContext(
            data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
        let image = artwork.cgImage(forProposedRect: nil, context: nil, hints: nil)
    else { throw CocoaError(.fileWriteUnknown) }
    context.interpolationQuality = .high
    let scale = CGFloat(pixels) / canvas.width
    context.scaleBy(x: scale, y: scale)
    context.saveGState()
    // Shadow values are in pixels, so they scale with the output.
    context.setShadow(
        offset: CGSize(width: 0, height: -10 * scale), blur: 20 * scale, color: CGColor(gray: 0, alpha: 0.3))
    context.addPath(shape)
    context.setFillColor(CGColor(gray: 0.5, alpha: 1))
    context.fillPath()
    context.restoreGState()
    context.addPath(shape)
    context.clip()
    context.draw(image, in: shapeFrame)
    guard let result = context.makeImage(),
        let png = NSBitmapImageRep(cgImage: result).representation(using: .png, properties: [:])
    else { throw CocoaError(.fileWriteUnknown) }
    return png
}

let iconSet = URL(fileURLWithPath: arguments[2])
try FileManager.default.createDirectory(at: iconSet, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale
        let name = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
        try render(pixels <= 32 ? small : large, pixels: pixels).write(to: iconSet.appendingPathComponent(name))
    }
}
try render(large, pixels: 1024).write(to: URL(fileURLWithPath: arguments[3]))
