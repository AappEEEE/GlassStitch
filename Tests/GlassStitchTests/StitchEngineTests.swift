import CoreGraphics
import Foundation
import XCTest
@testable import GlassStitch

final class StitchEngineTests: XCTestCase {
    private let shifts = [170, 180, 140]
    private let frameHeight = TestImages.frameHeight

    private func makeDocument() -> CGImage {
        TestImages.document(height: frameHeight + shifts.reduce(0, +))
    }

    private func makeFrames(from document: CGImage) -> [CGImage] {
        var starts = [0]
        for shift in shifts {
            starts.append(starts[starts.count - 1] + shift)
        }
        return starts.map { TestImages.frame(from: document, start: $0) }
    }

    func testSingleImageIsExportableWithoutAlignment() {
        let document = makeDocument()
        let frame = TestImages.frame(from: document, start: 0)
        let plan = StitchEngine.plan(imageCount: 1, crop: .zero) { _ in frame }

        XCTAssertNil(plan.fatalMessage)
        XCTAssertTrue(plan.isExportable)
        XCTAssertEqual(plan.totalHeight, frameHeight)
        XCTAssertEqual(plan.usedIndices, [0])
        XCTAssertTrue(plan.steps.isEmpty)
        XCTAssertTrue(plan.pairs.isEmpty)

        let rendered = StitchEngine.render(plan: plan, loader: { _ in frame }, maxPixels: 50_000_000)
        XCTAssertNotNil(rendered)
        if let rendered {
            TestImages.assertPixelsEqual(rendered, frame)
        }
    }

    func testStitchesEveryFrameAtExactShiftWithoutSeamDrift() {
        let document = makeDocument()
        let frames = makeFrames(from: document)
        let plan = StitchEngine.plan(imageCount: frames.count, crop: .zero) { frames[$0] }

        XCTAssertNil(plan.fatalMessage)
        XCTAssertTrue(plan.isExportable, "Unexpected blocking pairs: \(plan.pairs)")
        XCTAssertEqual(plan.steps.map(\.shift), shifts)
        XCTAssertEqual(plan.usedIndices, [0, 1, 2, 3])
        XCTAssertEqual(plan.totalHeight, document.height)
        XCTAssertEqual(plan.pairs.map(\.status), [.aligned, .aligned, .aligned])
        XCTAssertTrue(plan.duplicates.isEmpty)

        let rendered = StitchEngine.render(plan: plan, loader: { frames[$0] }, maxPixels: 50_000_000)
        XCTAssertNotNil(rendered)
        if let rendered {
            XCTAssertEqual(rendered.width, document.width)
            XCTAssertEqual(rendered.height, document.height)
            TestImages.assertPixelsEqual(rendered, document)
        }
    }

    func testDuplicateFrameIsSkippedAndDoesNotCreateExtraHeight() {
        let document = makeDocument()
        let frames = makeFrames(from: document)
        let withDuplicate = [frames[0], frames[1], frames[1], frames[2], frames[3]]
        let plan = StitchEngine.plan(imageCount: withDuplicate.count, crop: .zero) { withDuplicate[$0] }

        XCTAssertTrue(plan.isExportable)
        XCTAssertEqual(plan.duplicates, [2])
        XCTAssertEqual(plan.usedIndices, [0, 1, 3, 4])
        XCTAssertEqual(plan.steps.map(\.toIndex), [1, 3, 4])
        XCTAssertEqual(plan.steps.map(\.shift), shifts)
        XCTAssertEqual(plan.totalHeight, document.height)
        XCTAssertEqual(plan.pairs.map(\.status), [.aligned, .duplicate, .aligned, .aligned])

        let rendered = StitchEngine.render(plan: plan, loader: { withDuplicate[$0] }, maxPixels: 50_000_000)
        XCTAssertNotNil(rendered)
        if let rendered {
            TestImages.assertPixelsEqual(rendered, document)
        }
    }

    func testReversedOrderIsBlockedInsteadOfSilentlyMisaligned() {
        let document = makeDocument()
        let frames = makeFrames(from: document)
        let reversed = [frames[1], frames[0]]
        let plan = StitchEngine.plan(imageCount: reversed.count, crop: .zero) { reversed[$0] }

        XCTAssertFalse(plan.isExportable)
        XCTAssertEqual(plan.pairs.count, 1)
        XCTAssertEqual(plan.pairs.first?.status, .backward)
        XCTAssertEqual(plan.steps.count, 0)
        XCTAssertEqual(plan.totalHeight, frameHeight)
        XCTAssertNil(StitchEngine.render(plan: plan, loader: { reversed[$0] }))
    }

    func testUnrelatedFramesDoNotOverlap() {
        let first = TestImages.frame(from: TestImages.document(height: 1200, seed: 0), start: 0)
        let second = TestImages.frame(from: TestImages.document(height: 1200, seed: 3.7), start: 240)
        let frames = [first, second]
        let plan = StitchEngine.plan(imageCount: frames.count, crop: .zero) { frames[$0] }

        XCTAssertFalse(plan.isExportable)
        XCTAssertEqual(plan.pairs.count, 1)
        // Unrelated smooth patterns may have several equally implausible low-cost
        // alignments. Both labels are safe refusals; what matters is that none of
        // them is accepted as a stitched step.
        let status = plan.pairs.first?.status
        XCTAssertTrue(status == .noOverlap || status == .ambiguous, "Unexpected status: \(String(describing: status))")
        XCTAssertEqual(plan.usedIndices, [0])
        XCTAssertEqual(plan.steps.count, 0)
        XCTAssertEqual(plan.totalHeight, frameHeight)
        XCTAssertNil(StitchEngine.render(plan: plan, loader: { frames[$0] }))
    }

    func testLowUniquenessMarginIsReportedAsAmbiguous() {
        let document = makeDocument()
        let frames = makeFrames(from: document)
        var config = StitchConfiguration()
        config.minimumMargin = 10_000
        let plan = StitchEngine.plan(imageCount: 2, crop: .zero, loader: { frames[$0] }, config: config)

        XCTAssertFalse(plan.isExportable)
        XCTAssertEqual(plan.pairs.first?.status, .ambiguous)
        XCTAssertEqual(plan.steps.count, 0)
        XCTAssertNil(StitchEngine.render(plan: plan, loader: { frames[$0] }))
    }

    func testResolutionMismatchBlocksTheWholePlan() {
        let document = makeDocument()
        let frames = makeFrames(from: document)
        let smaller = TestImages.frame(
            from: TestImages.document(width: 380, height: document.height),
            start: shifts[0]
        )
        let mixed = [frames[0], smaller]
        let plan = StitchEngine.plan(imageCount: mixed.count, crop: .zero) { mixed[$0] }

        XCTAssertFalse(plan.isExportable)
        XCTAssertEqual(plan.pairs.first?.status, .resolutionMismatch)
        XCTAssertEqual(plan.totalHeight, frameHeight)
        XCTAssertNil(StitchEngine.render(plan: plan, loader: { mixed[$0] }))
    }

    func testCropRemovesFixedBarsAndStitchesOnlyScrollingContent() {
        let contentHeight = 510
        let contentShifts = [160, 150, 150]
        let totalContentHeight = contentHeight + contentShifts.reduce(0, +)
        let content = TestImages.document(height: totalContentHeight)
        var starts = [0]
        for shift in contentShifts {
            starts.append(starts[starts.count - 1] + shift)
        }
        let screenshots = starts.map {
            TestImages.framedScreenshot(document: content, start: $0, contentHeight: contentHeight)
        }
        XCTAssertEqual(screenshots[0].height, contentHeight + TestImages.topBar + TestImages.bottomBar)

        let crop = CropInsets(top: TestImages.topBar, bottom: TestImages.bottomBar)
        let plan = StitchEngine.plan(imageCount: screenshots.count, crop: crop) { screenshots[$0] }

        XCTAssertTrue(plan.isExportable, "Unexpected blocking pairs: \(plan.pairs)")
        XCTAssertEqual(plan.crop, crop)
        XCTAssertEqual(plan.height, contentHeight)
        XCTAssertEqual(plan.steps.map(\.shift), contentShifts)
        XCTAssertEqual(plan.totalHeight, totalContentHeight)

        let rendered = StitchEngine.render(plan: plan, loader: { screenshots[$0] }, maxPixels: 50_000_000)
        XCTAssertNotNil(rendered)
        if let rendered {
            XCTAssertEqual(rendered.width, content.width)
            XCTAssertEqual(rendered.height, totalContentHeight)
            TestImages.assertPixelsEqual(rendered, content, tolerance: 6)
        }
    }

    func testEmptyPlanReportsFatalMessage() {
        let plan = StitchEngine.plan(imageCount: 0, crop: .zero) { _ in
            fatalError("Loader must not be called for an empty request")
        }
        XCTAssertFalse(plan.isExportable)
        XCTAssertNotNil(plan.fatalMessage)
        XCTAssertTrue(plan.pairs.isEmpty)
    }

    func testOversizedCropIsRejected() {
        let document = makeDocument()
        // A very short screenshot: even the clamped 60% maximum leaves fewer
        // than the 32 rows required for a meaningful result.
        let frame = TestImages.frame(from: document, start: 0, height: 50)
        let plan = StitchEngine.plan(
            imageCount: 1,
            crop: CropInsets(top: 40, bottom: 0)
        ) { _ in frame }

        XCTAssertFalse(plan.isExportable)
        XCTAssertNotNil(plan.fatalMessage)
    }

    func testCropInsetsClampToSixtyPercentAndStayNonNegative() {
        let clamped = CropInsets(top: 700, bottom: -30).clamped(forHeight: 1000)
        XCTAssertEqual(clamped, CropInsets(top: 600, bottom: 0))
        let combined = CropInsets(top: 500, bottom: 300).clamped(forHeight: 1000)
        XCTAssertEqual(combined.total, 600)
        XCTAssertEqual(combined.top + combined.bottom, 600)
        XCTAssertGreaterThanOrEqual(combined.top, 0)
        XCTAssertGreaterThanOrEqual(combined.bottom, 0)
        XCTAssertEqual(CropInsets(top: 10, bottom: 20).clamped(forHeight: 0), .zero)
    }

    func testScaledDimensionsNeverExceedPixelBudget() {
        let unchanged = StitchEngine.scaledDimensions(
            width: 390, height: 520, totalHeight: 1010, maxPixels: 28_000_000
        )
        XCTAssertEqual(unchanged.width, 390)
        XCTAssertEqual(unchanged.height, 1010)

        let scaled = StitchEngine.scaledDimensions(
            width: 1000, height: 2000, totalHeight: 10_000, maxPixels: 5_000_000
        )
        XCTAssertEqual(scaled.width, 707)
        XCTAssertEqual(scaled.height, 7071)
        XCTAssertLessThanOrEqual(scaled.width * scaled.height, 5_000_000)
        XCTAssertGreaterThan(scaled.width, 0)
        XCTAssertGreaterThan(scaled.height, 0)
    }

    func testInvalidImageInTheMiddleBlocksExportWithoutCrashing() {
        let document = makeDocument()
        let frames = makeFrames(from: document)
        let plan = StitchEngine.plan(imageCount: 3, crop: .zero) { index in
            if index == 1 { throw StitchError.cannotDecodeImage(index) }
            return frames[index]
        }
        XCTAssertFalse(plan.isExportable)
        XCTAssertEqual(plan.pairs.count, 2)
        XCTAssertEqual(plan.pairs[0].status, .invalid)
        XCTAssertEqual(plan.pairs[1].status, .aligned)
        XCTAssertEqual(plan.pairs[1].baseIndex, 0)
        XCTAssertEqual(plan.pairs[1].currentIndex, 2)
        XCTAssertEqual(plan.usedIndices, [0, 2])
        // Frame 2 starts 170 + 180 rows below frame 0, so it still overlaps the
        // last valid frame even though the middle decode failed.
        XCTAssertEqual(plan.steps.map(\.shift), [shifts[0] + shifts[1]])
        XCTAssertEqual(plan.totalHeight, frameHeight + shifts[0] + shifts[1])
    }
}
