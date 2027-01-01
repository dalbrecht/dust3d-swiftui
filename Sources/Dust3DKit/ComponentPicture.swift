import CoreGraphics
import Foundation

/// A small, square picture of one component, independent of Metal and of native storage.
public struct ComponentPicture: Equatable, Sendable {
    /// Pixel width and height.
    public let side: Int
    /// Tightly packed RGBA8 rows in sRGB, premultiplied by alpha, top row first.
    public let pixels: Data

    /// Create an image that retains the owned pixels.
    /// - Returns: An sRGB image, or nil if Core Graphics cannot create it.
    public func makeCGImage() -> CGImage? {
        guard pixels.count == side * side * 4, let space = CGColorSpace(name: CGColorSpace.sRGB),
            let provider = CGDataProvider(data: pixels as CFData)
        else { return nil }
        return CGImage(
            width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider,
            decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

/// Generator-space geometry of one component, copied from the native preview batch.
struct ComponentPictureGeometry: Sendable {
    struct Triangle: Sendable {
        let first: Int
        let second: Int
        let third: Int
        /// Corner texture coordinates with the origin at the top left, or nil without an image mapping.
        let uvs: [SIMD2<Double>]?
    }

    var positions: [SIMD3<Double>] = []
    var colors: [SIMD3<Double>] = []
    var triangles: [Triangle] = []
    /// A cut face has this outline, in -1...1 coordinates, and no triangles.
    var outline: [SIMD2<Double>] = []
    var colorImageID = ""
}

/// CPU drawing keeps many tiny pictures away from the main actor and the viewport's GPU resources.
enum ComponentPictureRenderer {
    static let allowedSides = 16...256
    private static let samples = 2

    /// Draw a component from Qt's thumbnail angle: 30 degrees down and 45 degrees around, fitted to the square.
    static func render(_ geometry: ComponentPictureGeometry, image: MeshBakeImage?, side: Int) throws
        -> ComponentPicture?
    {
        guard geometry.triangles.isEmpty else {
            return try renderSurface(geometry, image: image, side: side)
        }
        return renderOutline(geometry.outline, side: side)
    }

    private static func renderSurface(_ geometry: ComponentPictureGeometry, image: MeshBakeImage?, side: Int) throws
        -> ComponentPicture?
    {
        let size = side * samples
        guard let points = project(geometry, size: Double(size)) else { return nil }
        var depth = [Double](repeating: -.infinity, count: size * size)
        // Each sample holds encoded color and coverage.
        var canvas = [SIMD4<Double>](repeating: .zero, count: size * size)
        try (image?.pixels ?? Data()).withUnsafeBytes { (texels: UnsafeRawBufferPointer) in
            for (index, triangle) in geometry.triangles.enumerated() {
                if index.isMultiple(of: 256) { try Task.checkCancellation() }
                let a = points[triangle.first]
                let b = points[triangle.second]
                let c = points[triangle.third]
                let area = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
                guard abs(area) > 1e-9 else { continue }
                let light = brightness(a, b, c)
                let columns = range(a.x, b.x, c.x, size: size)
                for row in range(a.y, b.y, c.y, size: size) {
                    for column in columns {
                        let x = Double(column) + 0.5
                        let y = Double(row) + 0.5
                        let v = ((x - a.x) * (c.y - a.y) - (y - a.y) * (c.x - a.x)) / area
                        let w = ((b.x - a.x) * (y - a.y) - (b.y - a.y) * (x - a.x)) / area
                        let u = 1 - v - w
                        // Rounding must not open pinholes along shared edges.
                        guard min(u, v, w) >= -1e-9 else { continue }
                        let z = u * a.z + v * b.z + w * c.z
                        let target = row * size + column
                        guard z > depth[target] else { continue }
                        depth[target] = z
                        var color: SIMD3<Double> = geometry.colors[triangle.first] * u
                        color += geometry.colors[triangle.second] * v
                        color += geometry.colors[triangle.third] * w
                        if let image, let uvs = triangle.uvs {
                            var uv: SIMD2<Double> = uvs[0] * u
                            uv += uvs[1] * v
                            uv += uvs[2] * w
                            let texel = sample(image, texels, at: uv)
                            let source = SIMD3<Double>(texel.x, texel.y, texel.z)
                            color += (source - color) * texel.w
                        }
                        canvas[target] = SIMD4(color * light, 1)
                    }
                }
            }
        }
        return ComponentPicture(side: side, pixels: reduce(canvas, side: side))
    }

    /// Rotate like the app's orbit camera, then fit the used vertices. Larger depth is nearer.
    private static func project(_ geometry: ComponentPictureGeometry, size: Double) -> [SIMD3<Double>]? {
        let yaw = -Double.pi / 4
        let pitch = Double.pi / 6
        var points: [SIMD3<Double>] = geometry.positions.map { position in
            let x: Double = cos(yaw) * position.x + sin(yaw) * position.z
            let turned: Double = cos(yaw) * position.z - sin(yaw) * position.x
            let y: Double = cos(pitch) * position.y - sin(pitch) * turned
            let z: Double = sin(pitch) * position.y + cos(pitch) * turned
            return SIMD3<Double>(x, y, z)
        }
        var low = SIMD3<Double>(repeating: .infinity)
        var high = SIMD3<Double>(repeating: -.infinity)
        for triangle in geometry.triangles {
            for index in [triangle.first, triangle.second, triangle.third] {
                low = pointwiseMin(low, points[index])
                high = pointwiseMax(high, points[index])
            }
        }
        let extent = max(high.x - low.x, high.y - low.y)
        guard extent.isFinite, extent > 0 else { return nil }
        let scale = size * 0.92 / extent
        let middle = (low + high) / 2
        guard scale.isFinite else { return nil }
        for index in points.indices {
            let offset = (points[index] - middle) * scale
            points[index] = SIMD3(size / 2 + offset.x, size / 2 - offset.y, offset.z)
        }
        return points
    }

    /// Flat faces under the viewport shader's two lights, visible from both sides.
    private static func brightness(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ c: SIMD3<Double>) -> Double {
        // Screen rows grow downward, so flip them back before measuring the normal.
        let first = SIMD3<Double>(b.x - a.x, a.y - b.y, b.z - a.z)
        let second = SIMD3<Double>(c.x - a.x, a.y - c.y, c.z - a.z)
        let x: Double = first.y * second.z - first.z * second.y
        let y: Double = first.z * second.x - first.x * second.z
        let z: Double = first.x * second.y - first.y * second.x
        let normal = SIMD3<Double>(x, y, z)
        let key = SIMD3<Double>(-0.5, 0.8, 0.7)
        let fill = SIMD3<Double>(0.6, 0.1, -0.5)
        func facing(_ light: SIMD3<Double>) -> Double {
            let lengths: Double = (normal * normal).sum() * (light * light).sum()
            return abs((normal * light).sum()) / lengths.squareRoot()
        }
        return 0.25 + 0.55 * facing(key) + 0.2 * facing(fill)
    }

    private static func range(_ a: Double, _ b: Double, _ c: Double, size: Int) -> Range<Int> {
        let limit = Double(size)
        let lower = Int(min(limit, max(0, min(a, b, c).rounded(.down))))
        let upper = Int(min(limit, max(0, max(a, b, c).rounded(.up))))
        return lower..<max(lower, upper)
    }

    /// Nearest straight-alpha sample from a repeating image.
    private static func sample(_ image: MeshBakeImage, _ texels: UnsafeRawBufferPointer, at uv: SIMD2<Double>)
        -> SIMD4<Double>
    {
        let wrapped = uv - uv.rounded(.down)
        let column = min(image.width - 1, Int(wrapped.x * Double(image.width)))
        let row = min(image.height - 1, Int(wrapped.y * Double(image.height)))
        let offset = row * image.rowStride + column * 4
        guard offset >= 0, offset + 4 <= texels.count else { return .zero }
        let bytes = SIMD4<UInt8>(texels[offset], texels[offset + 1], texels[offset + 2], texels[offset + 3])
        return SIMD4<Double>(bytes) / 255
    }

    private static func reduce(_ canvas: [SIMD4<Double>], side: Int) -> Data {
        let size = side * samples
        var pixels = Data(capacity: side * side * 4)
        for row in 0..<side {
            for column in 0..<side {
                var total = SIMD4<Double>.zero
                for y in 0..<samples {
                    for x in 0..<samples {
                        total += canvas[(row * samples + y) * size + column * samples + x]
                    }
                }
                let value = total / Double(samples * samples)
                // Coverage already weights the color, which makes it premultiplied.
                let alpha = (value.w * 255).rounded()
                for channel in 0..<3 {
                    pixels.append(UInt8(min(alpha, max(0, (value[channel] * 255).rounded()))))
                }
                pixels.append(UInt8(alpha))
            }
        }
        return pixels
    }

    /// Cut faces keep Qt's flat front view: a red outline over a light fill.
    private static func renderOutline(_ outline: [SIMD2<Double>], side: Int) -> ComponentPicture? {
        guard outline.count > 1, let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        let points = outline.map { point in
            let position: SIMD2<Double> = (point * 0.7 + 1) * (Double(side) / 2)
            return CGPoint(x: position.x, y: position.y)
        }
        let red = CGColor(srgbRed: 0.99, green: 0.4, blue: 0.13, alpha: 1)
        context.addLines(between: points)
        context.closePath()
        context.setLineWidth(max(1, Double(side) / 36))
        context.setLineJoin(.round)
        context.setStrokeColor(red)
        context.setFillColor(red.copy(alpha: 0.18) ?? red)
        context.drawPath(using: .fillStroke)
        guard let data = context.data else { return nil }
        return ComponentPicture(side: side, pixels: Data(bytes: data, count: side * side * 4))
    }
}
