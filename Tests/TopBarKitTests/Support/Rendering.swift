import SwiftUI
import Testing

@testable import TopBarKit

enum Marker {
    case red
    case blue

    var color: Color {
        switch self {
        case .red: Color(.sRGB, red: 1, green: 0, blue: 0)
        case .blue: Color(.sRGB, red: 0, green: 0, blue: 1)
        }
    }

    // Allows small shifts from color management and antialiased edges.
    fileprivate func matches(red: UInt8, green: UInt8, blue: UInt8) -> Bool {
        switch self {
        case .red: red > 200 && green < 60 && blue < 60
        case .blue: red < 60 && green < 60 && blue > 200
        }
    }
}

// Pixel coordinates have their origin at the top left; scale is 1 so pixels match points.
struct RenderedImage {
    private let width: Int
    private let height: Int
    // Premultiplied RGBA, 8 bits per channel, sRGB, top row first.
    private let pixels: [UInt8]

    init(_ cgImage: CGImage) {
        width = cgImage.width
        height = cgImage.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        pixels.withUnsafeMutableBytes { buffer in
            let context = CGContext(
                data: buffer.baseAddress,
                width: cgImage.width,
                height: cgImage.height,
                bitsPerComponent: 8,
                bytesPerRow: cgImage.width * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )!
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: cgImage.width, height: cgImage.height))
        }
        self.pixels = pixels
    }

    func rows(of marker: Marker) -> ClosedRange<Int>? {
        span((0..<height).filter { y in (0..<width).contains { x in isMarker(marker, x: x, y: y) } })
    }

    func columns(of marker: Marker) -> ClosedRange<Int>? {
        span((0..<width).filter { x in (0..<height).contains { y in isMarker(marker, x: x, y: y) } })
    }

    private func span(_ sortedIndices: [Int]) -> ClosedRange<Int>? {
        guard let first = sortedIndices.first, let last = sortedIndices.last else { return nil }
        return first...last
    }

    private func isMarker(_ marker: Marker, x: Int, y: Int) -> Bool {
        let index = (y * width + x) * 4
        return pixels[index + 3] > 200
            && marker.matches(red: pixels[index], green: pixels[index + 1], blue: pixels[index + 2])
    }
}

func render(
    _ scene: some BarScene,
    width: CGFloat = 200,
    sourceLocation: SourceLocation = #_sourceLocation
) throws -> RenderedImage {
    let bar = scene._makeBar()
    return try render(
        bar.content
            .frame(width: width, height: bar.settings.height)
            .environment(\.layoutDirection, .leftToRight),
        sourceLocation: sourceLocation
    )
}

func renderPopup(
    _ content: some PopupContent,
    size: CGSize = CGSize(width: 200, height: 100),
    sourceLocation: SourceLocation = #_sourceLocation
) throws -> RenderedImage {
    try render(
        VStack(alignment: .leading, spacing: 0) {
            content._makeView()
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .environment(\.layoutDirection, .leftToRight)
        .environment(\.fillsBarHeight, false)
        .environment(\.contentAxis, .vertical),
        sourceLocation: sourceLocation
    )
}

private func render(_ view: some View, sourceLocation: SourceLocation) throws -> RenderedImage {
    let renderer = ImageRenderer(content: view)
    renderer.scale = 1
    let image = try #require(renderer.cgImage, "ImageRenderer produced no image", sourceLocation: sourceLocation)
    return RenderedImage(image)
}
