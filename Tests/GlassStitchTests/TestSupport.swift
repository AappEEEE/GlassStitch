import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import GlassStitch

enum TestImages {
    static let width = 390
    static let frameHeight = 520
    static let topBar = 40
    static let bottomBar = 50

    static func document(width: Int = width, height: Int, seed: Double = 0) -> CGImage {
        makeImage(width: width, height: height) { x, y in
            let fx = Double(x)
            let fy = Double(y)
            let r = 132
                + 58 * sin(fx * 0.061 + fy * 0.083 + seed)
                + 34 * sin(fx * 0.019 - fy * 0.047 + seed * 2.1)
                + 22 * cos(fy * 0.129 + fx * 0.011 + seed * 0.7)
            let g = 126
                + 56 * sin(fx * 0.031 + fy * 0.107 + 1.3 + seed * 1.3)
                + 36 * cos(fx * 0.071 - fy * 0.023 + 0.4 + seed * 0.5)
                + 20 * sin(fy * 0.157 + fx * 0.017 + seed)
            let b = 136
                + 52 * cos(fx * 0.053 - fy * 0.071 + 0.6 + seed * 0.8)
                + 32 * sin(fx * 0.023 + fy * 0.059 + 2.2 + seed * 1.7)
                + 18 * cos(fy * 0.143 + seed)
            return (UInt8(clamping: Int(r.rounded())),
                    UInt8(clamping: Int(g.rounded())),
                    UInt8(clamping: Int(b.rounded())))
        }
    }

    static func makeImage(
        width: Int,
        height: Int,
        pixel: (Int, Int) -> (UInt8, UInt8, UInt8)
    ) -> CGImage {
        var bytes = [UInt8](repeating: 255, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let value = pixel(x, y)
                let index = (y * width + x) * 4
                bytes[index] = value.0
                bytes[index + 1] = value.1
                bytes[index + 2] = value.2
                bytes[index + 3] = 255
            }
        }
        let data = Data(bytes) as CFData
        guard let provider = CGDataProvider(data: data) else {
            fatalError("Unable to create test image provider")
        }
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue)
            .union(.byteOrder32Big)
        guard let image = CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: bitmapInfo,
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        ) else {
            fatalError("Unable to create test CGImage")
        }
        return image
    }

    static func frame(from document: CGImage, start: Int, height: Int = frameHeight) -> CGImage {
        guard let cropped = document.cropping(
            to: CGRect(x: 0, y: start, width: document.width, height: height)
        ) else {
            fatalError("Invalid test frame crop")
        }
        return cropped
    }

    /// Simulates a fixed status bar and home indicator around a scrolling content area.
    static func framedScreenshot(
        document: CGImage,
        start: Int,
        contentHeight: Int
    ) -> CGImage {
        guard let content = document.cropping(
            to: CGRect(x: 0, y: start, width: document.width, height: contentHeight)
        ) else {
            fatalError("Invalid content crop")
        }
        let totalHeight = topBar + contentHeight + bottomBar
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let context = CGContext(
            data: nil,
            width: document.width,
            height: totalHeight,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
                | CGBitmapInfo.byteOrder32Big.rawValue
        ) else {
            fatalError("Unable to create test screenshot context")
        }
        let width = CGFloat(document.width)
        // CoreGraphics bitmap contexts use a bottom-left origin.
        context.setFillColor(CGColor(red: 0.94, green: 0.95, blue: 0.98, alpha: 1))
        context.fill(CGRect(x: 0, y: totalHeight - topBar, width: width, height: topBar))
        context.setFillColor(CGColor(red: 0.08, green: 0.09, blue: 0.12, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: bottomBar))
        context.draw(content, in: CGRect(x: 0, y: bottomBar, width: width, height: contentHeight))
        guard let image = context.makeImage() else {
            fatalError("Unable to render test screenshot")
        }
        return image
    }

    static func pngData(_ image: CGImage) -> Data {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            output, UTType.png.identifier as CFString, 1, nil
        ) else {
            fatalError("Unable to create PNG destination")
        }
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return output as Data
    }

    static func rgbaBytes(_ image: CGImage) -> [UInt8] {
        let width = image.width
        let height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
            | CGBitmapInfo.byteOrder32Big.rawValue
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: colorSpace,
                bitmapInfo: bitmapInfo
            ) else {
                return false
            }
            context.interpolationQuality = .none
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        XCTAssertTrue(drawn)
        return bytes
    }

    static func assertPixelsEqual(
        _ actual: CGImage,
        _ expected: CGImage,
        tolerance: Int = 4,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(actual.width, expected.width, "Width mismatch", file: file, line: line)
        XCTAssertEqual(actual.height, expected.height, "Height mismatch", file: file, line: line)
        guard actual.width == expected.width, actual.height == expected.height else { return }
        let actualBytes = rgbaBytes(actual)
        let expectedBytes = rgbaBytes(expected)
        guard actualBytes.count == expectedBytes.count else {
            XCTFail("Pixel buffer size mismatch", file: file, line: line)
            return
        }
        var worst = 0
        var worstIndex = -1
        for index in stride(from: 0, to: actualBytes.count, by: 4) {
            for channel in 0..<3 {
                let difference = abs(Int(actualBytes[index + channel]) - Int(expectedBytes[index + channel]))
                if difference > worst {
                    worst = difference
                    worstIndex = index / 4
                }
            }
        }
        if worst > tolerance {
            let x = worstIndex % actual.width
            let y = worstIndex / actual.width
            XCTFail(
                "Pixel mismatch at (\(x), \(y)): max channel difference \(worst) exceeds \(tolerance)",
                file: file,
                line: line
            )
        }
    }
}
