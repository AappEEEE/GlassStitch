import CoreGraphics
import Foundation
import XCTest
@testable import GlassStitch

final class ImagePipelineTests: XCTestCase {
    func testPNGThumbnailRoundTripsWithCorrectDimensions() {
        let original = TestImages.document(width: 390, height: 260)
        let data = TestImages.pngData(original)
        let metadata = ImageDecoder.metadata(from: data)
        XCTAssertEqual(metadata?.pixelWidth, 390)
        XCTAssertEqual(metadata?.pixelHeight, 260)
        XCTAssertEqual(metadata?.orientation, 1)

        let decoded = ImageDecoder.cgImage(from: data)
        XCTAssertNotNil(decoded)
        XCTAssertEqual(decoded?.width, 390)
        XCTAssertEqual(decoded?.height, 260)

        let thumbnail = ImageDecoder.thumbnail(from: data, maxPixelSize: 120)
        XCTAssertNotNil(thumbnail)
        if let thumbnail {
            XCTAssertEqual(thumbnail.size.width, 120)
            XCTAssertLessThanOrEqual(thumbnail.size.height, 120)
        }
    }

    func testImportedImageFactoryDecodesToExpectedDisplayDimensions() {
        let original = TestImages.document(width: 390, height: 520)
        let data = TestImages.pngData(original)
        let imported = ImportedImageFactory.make(data: data, source: .files)
        XCTAssertNotNil(imported)
        XCTAssertEqual(imported?.pixelWidth, 390)
        XCTAssertEqual(imported?.pixelHeight, 520)
        XCTAssertEqual(imported?.source, .files)
        XCTAssertEqual(imported?.data, data)
        XCTAssertNotNil(imported?.thumbnail)
    }

    func testInvalidDataIsRejectedCleanly() {
        let data = Data("not an image".utf8)
        XCTAssertNil(ImageDecoder.metadata(from: data))
        XCTAssertNil(ImageDecoder.cgImage(from: data))
        XCTAssertNil(ImportedImageFactory.make(data: data, source: .paste))
    }

    func testEveryExportFormatWritesADecodableFile() throws {
        let image = TestImages.document(width: 180, height: 260)
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("GlassStitchTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        for format in ExportFormat.allCases {
            let url = directory.appendingPathComponent("export.\(format.fileExtension)")
            try ImageExporter.write(cgImage: image, format: format, to: url)
            XCTAssertTrue(FileManager.default.fileExists(atPath: url.path), "Missing \(format.title) output")
            let size = try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber
            XCTAssertGreaterThan(size?.intValue ?? 0, 0, "Empty \(format.title) output")
            let decoded = ImageDecoder.cgImage(from: try Data(contentsOf: url))
            XCTAssertNotNil(decoded, "Cannot decode \(format.title) output")
            XCTAssertEqual(decoded?.width, image.width)
            XCTAssertEqual(decoded?.height, image.height)
        }
    }

    func testExportPlanWithSingleImageWritesLosslessPNGAtFullSize() throws {
        let document = TestImages.document(height: 400)
        let frame = TestImages.frame(from: document, start: 0, height: 400)
        let plan = StitchEngine.plan(imageCount: 1, crop: .zero) { _ in frame }
        let rendered = try XCTUnwrap(StitchEngine.render(plan: plan, loader: { _ in frame }))
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("GlassStitchTests-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: url) }
        try ImageExporter.write(cgImage: rendered, format: .png, to: url)
        let decoded = try XCTUnwrap(ImageDecoder.cgImage(from: try Data(contentsOf: url)))
        XCTAssertEqual(decoded.width, 390)
        XCTAssertEqual(decoded.height, 400)
        TestImages.assertPixelsEqual(decoded, document, tolerance: 3)
    }
}
