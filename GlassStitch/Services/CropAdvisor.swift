import Foundation
import CoreGraphics
import UIKit

/// Suggests fixed chrome at the very top and bottom of a screenshot set.
/// It deliberately only inspects rows that stay nearly identical across every screenshot,
/// and the suggestion is always editable by the user.
enum CropAdvisor {
    static func suggest(images: [ImportedImage]) -> CropInsets {
        guard images.count >= 2 else { return .zero }
        var rasters: [GrayImage] = []
        for image in images {
            guard let cgImage = image.thumbnail.cgImage,
                  let raster = GrayImage.from(cgImage, crop: .zero) else {
                return .zero
            }
            rasters.append(raster)
        }
        return suggest(rasters: rasters, fullHeight: images[0].pixelHeight)
    }

    static func suggest(cgImages: [CGImage]) -> CropInsets {
        guard cgImages.count >= 2, let first = cgImages.first else { return .zero }
        var rasters: [GrayImage] = []
        for image in cgImages {
            guard image.width == first.width, image.height == first.height,
                  let raster = GrayImage.from(image, crop: .zero) else {
                return .zero
            }
            rasters.append(raster)
        }
        return suggest(rasters: rasters, fullHeight: first.height)
    }

    private static func suggest(rasters: [GrayImage], fullHeight: Int) -> CropInsets {
        guard rasters.count >= 2, let first = rasters.first else { return .zero }
        let width = first.width
        let height = first.height
        guard width > 0, height > 32,
              rasters.allSatisfy({ $0.width == width && $0.height == height }) else {
            return .zero
        }

        let pairCount = rasters.count - 1
        var rowDifference = [Double](repeating: 0, count: height)
        for index in 1..<rasters.count {
            let previous = rasters[index - 1].pixels
            let current = rasters[index].pixels
            for y in 0..<height {
                let row = y * width
                var sum = 0
                for x in 0..<width {
                    let difference = Int(previous[row + x]) - Int(current[row + x])
                    sum += difference >= 0 ? difference : -difference
                }
                rowDifference[y] += Double(sum) / Double(width * 255)
            }
        }
        for y in 0..<height {
            rowDifference[y] /= Double(pairCount)
        }
        let overall = rowDifference.reduce(0, +) / Double(height)
        guard overall >= 0.02 else { return .zero }

        let band = max(2, min(6, height / 24))
        func trailingAverage(endingAt end: Int) -> Double {
            let start = max(0, end - band + 1)
            var sum = 0.0
            for y in start...end { sum += rowDifference[y] }
            return sum / Double(end - start + 1)
        }
        func leadingAverage(startingAt start: Int) -> Double {
            let end = min(height, start + band)
            var sum = 0.0
            for y in start..<end { sum += rowDifference[y] }
            return sum / Double(max(1, end - start))
        }

        let threshold = 0.035
        let maxBand = max(1, Int(Double(height) * 0.24))
        var topRows = 0
        for y in 0..<maxBand {
            if trailingAverage(endingAt: y) > threshold { break }
            topRows = y + 1
        }
        var bottomRows = 0
        for k in 0..<maxBand {
            let start = height - 1 - k
            if leadingAverage(startingAt: start) > threshold { break }
            bottomRows = k + 1
        }

        if topRows < 3 { topRows = 0 }
        if bottomRows < 3 { bottomRows = 0 }
        let maxTotal = Int(Double(height) * 0.60)
        if topRows + bottomRows > maxTotal {
            bottomRows = max(0, maxTotal - topRows)
        }
        guard topRows + bottomRows > 0 else { return .zero }

        let top = Int((Double(fullHeight) * Double(topRows) / Double(height)).rounded())
        let bottom = Int((Double(fullHeight) * Double(bottomRows) / Double(height)).rounded())
        return CropInsets(top: top, bottom: bottom).clamped(forHeight: fullHeight)
    }
}
