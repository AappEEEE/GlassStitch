import Foundation
import CoreGraphics

struct StitchConfiguration: Sendable {
    var minimumOverlapFraction: Double = 0.20
    var coarseWidth: Int = 64
    var mediumWidth: Int = 240
    var maxResidual: Double = 18.0
    var minimumMargin: Double = 0.75
    var marginForFullConfidence: Double = 4.0
    var duplicateShiftThreshold: Int = 2
    var duplicateResidualThreshold: Double = 3.0
    var retainedBandFraction: Double = 0.80
    var candidateLimit: Int = 4
}

/// A row-major 8-bit grayscale raster used by the multi-scale registration search.
struct GrayImage: Sendable {
    let width: Int
    let height: Int
    let pixels: [UInt8]

    static func from(_ image: CGImage, crop: CropInsets) -> GrayImage? {
        let clamped = crop.clamped(forHeight: image.height)
        let contentHeight = image.height - clamped.total
        guard image.width > 1, contentHeight > 1 else { return nil }
        guard let content = image.cropping(
            to: CGRect(x: 0, y: clamped.top, width: image.width, height: contentHeight)
        ) else {
            return nil
        }

        var bytes = [UInt8](repeating: 0, count: image.width * contentHeight)
        let colorSpace = CGColorSpaceCreateDeviceGray()
        let drew = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: image.width,
                height: contentHeight,
                bitsPerComponent: 8,
                bytesPerRow: image.width,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else {
                return false
            }
            context.interpolationQuality = .none
            context.draw(content, in: CGRect(x: 0, y: 0, width: image.width, height: contentHeight))
            return true
        }
        guard drew else { return nil }
        return GrayImage(width: image.width, height: contentHeight, pixels: bytes)
    }

    /// Bilinear resampling. Uses a pixel-center mapping so downsampled edges stay aligned.
    func resized(toWidth targetWidth: Int) -> GrayImage {
        let newWidth = max(1, min(targetWidth, width))
        if newWidth == width { return self }
        let newHeight = max(1, Int((Double(height) * Double(newWidth) / Double(width)).rounded()))
        var output = [UInt8](repeating: 0, count: newWidth * newHeight)
        let scaleX = Double(width) / Double(newWidth)
        let scaleY = Double(height) / Double(newHeight)

        pixels.withUnsafeBufferPointer { source in
            output.withUnsafeMutableBufferPointer { destination in
                for y in 0..<newHeight {
                    let fy = (Double(y) + 0.5) * scaleY - 0.5
                    let y0 = Int(floor(fy))
                    let wy = fy - Double(y0)
                    let ya = min(max(y0, 0), height - 1)
                    let yb = min(max(y0 + 1, 0), height - 1)
                    let rowA = ya * width
                    let rowB = yb * width
                    let outRow = y * newWidth
                    for x in 0..<newWidth {
                        let fx = (Double(x) + 0.5) * scaleX - 0.5
                        let x0 = Int(floor(fx))
                        let wx = fx - Double(x0)
                        let xa = min(max(x0, 0), width - 1)
                        let xb = min(max(x0 + 1, 0), width - 1)
                        let top = Double(source[rowA + xa]) * (1 - wx) + Double(source[rowA + xb]) * wx
                        let bottom = Double(source[rowB + xa]) * (1 - wx) + Double(source[rowB + xb]) * wx
                        let value = top * (1 - wy) + bottom * wy
                        destination[outRow + x] = UInt8(clamping: Int(value.rounded()))
                    }
                }
            }
        }
        return GrayImage(width: newWidth, height: newHeight, pixels: output)
    }

    private func blurred3x3() -> GrayImage {
        guard width >= 3, height >= 3 else { return self }
        var output = [UInt8](repeating: 0, count: width * height)
        pixels.withUnsafeBufferPointer { source in
            output.withUnsafeMutableBufferPointer { destination in
                for y in 1..<(height - 1) {
                    for x in 1..<(width - 1) {
                        let i = y * width + x
                        let sum =
                            Int(source[i - width - 1]) + Int(source[i - width]) + Int(source[i - width + 1]) +
                            Int(source[i - 1]) + Int(source[i]) + Int(source[i + 1]) +
                            Int(source[i + width - 1]) + Int(source[i + width]) + Int(source[i + width + 1])
                        destination[i] = UInt8(sum / 9)
                    }
                }
            }
        }
        return GrayImage(width: width, height: height, pixels: output)
    }

    /// Lightly smoothed Sobel gradient magnitude. Brightness-only changes are ignored,
    /// while text strokes and icon edges remain stable under normal UI rendering.
    func structureMap() -> GrayImage {
        guard width >= 3, height >= 3 else {
            return GrayImage(width: width, height: height, pixels: [UInt8](repeating: 0, count: width * height))
        }
        let blurred = blurred3x3()
        var output = [UInt8](repeating: 0, count: width * height)
        blurred.pixels.withUnsafeBufferPointer { source in
            output.withUnsafeMutableBufferPointer { destination in
                for y in 1..<(height - 1) {
                    for x in 1..<(width - 1) {
                        let i = y * width + x
                        let gx =
                            Int(source[i - width + 1]) + 2 * Int(source[i + 1]) + Int(source[i + width + 1]) -
                            Int(source[i - width - 1]) - 2 * Int(source[i - 1]) - Int(source[i + width - 1])
                        let gy =
                            Int(source[i + width - 1]) + 2 * Int(source[i + width]) + Int(source[i + width + 1]) -
                            Int(source[i - width - 1]) - 2 * Int(source[i - width]) - Int(source[i - width + 1])
                        destination[i] = UInt8(min(255, (abs(gx) + abs(gy)) / 4))
                    }
                }
            }
        }
        return GrayImage(width: width, height: height, pixels: output)
    }
}

enum StitchError: LocalizedError {
    case invalidImageIndex(Int)
    case cannotDecodeImage(Int)

    var errorDescription: String? {
        switch self {
        case .invalidImageIndex(let index): return "截图索引 \(index) 超出范围"
        case .cannotDecodeImage(let index): return "无法解码第 \(index + 1) 张截图"
        }
    }
}

struct ImageLoader {
    let dataList: [Data]

    func load(_ index: Int) throws -> CGImage {
        guard dataList.indices.contains(index) else { throw StitchError.invalidImageIndex(index) }
        guard let image = ImageDecoder.cgImage(from: dataList[index]) else {
            throw StitchError.cannotDecodeImage(index)
        }
        return image
    }
}

enum StitchEngine {
    private struct RawMatch {
        let shift: Int
        let overlap: Int
        let residual: Double
        let margin: Double
        let confidence: Double
        let accepted: Bool
    }

    // MARK: - Planning

    static func plan(
        imageCount: Int,
        crop: CropInsets,
        loader: (Int) throws -> CGImage,
        config: StitchConfiguration = StitchConfiguration()
    ) -> StitchPlan {
        guard imageCount > 0 else {
            return failurePlan(message: "没有可拼接的截图")
        }
        let firstImage: CGImage
        do {
            firstImage = try loader(0)
        } catch {
            return failurePlan(message: "无法读取第 1 张截图")
        }
        let width = firstImage.width
        let fullHeight = firstImage.height
        guard width > 1, fullHeight > 1 else {
            return failurePlan(message: "第 1 张截图的尺寸无效")
        }
        let clamped = crop.clamped(forHeight: fullHeight)
        let contentHeight = fullHeight - clamped.total
        guard contentHeight >= 32 else {
            return failurePlan(width: width, height: contentHeight, crop: clamped, message: "裁剪区域过大，剩余内容太短")
        }
        guard let firstGray = GrayImage.from(firstImage, crop: clamped) else {
            return failurePlan(width: width, height: contentHeight, crop: clamped, message: "无法读取第 1 张截图的内容区域")
        }
        if imageCount == 1 {
            return StitchPlan(
                width: width,
                height: contentHeight,
                crop: clamped,
                steps: [],
                pairs: [],
                duplicates: [],
                usedIndices: [0],
                totalHeight: contentHeight,
                fatalMessage: nil
            )
        }

        var baseIndex = 0
        var baseGray = firstGray
        var totalHeight = contentHeight
        var steps: [AlignmentStep] = []
        var pairs: [PairAlignment] = []
        var duplicates: [Int] = []
        var usedIndices = [0]

        for index in 1..<imageCount {
            let image: CGImage
            do {
                image = try loader(index)
            } catch {
                pairs.append(PairAlignment(
                    baseIndex: baseIndex, currentIndex: index, status: .invalid,
                    shift: nil, overlap: nil, confidence: nil, residual: nil, margin: nil,
                    message: "无法读取第 \(index + 1) 张截图"
                ))
                continue
            }
            guard image.width == width, image.height == fullHeight else {
                pairs.append(PairAlignment(
                    baseIndex: baseIndex, currentIndex: index, status: .resolutionMismatch,
                    shift: nil, overlap: nil, confidence: nil, residual: nil, margin: nil,
                    message: "第 \(index + 1) 张截图的分辨率与第 1 张不一致（需要 \(width) × \(fullHeight)，实际 \(image.width) × \(image.height)）"
                ))
                continue
            }
            guard let nextGray = GrayImage.from(image, crop: clamped) else {
                pairs.append(PairAlignment(
                    baseIndex: baseIndex, currentIndex: index, status: .invalid,
                    shift: nil, overlap: nil, confidence: nil, residual: nil, margin: nil,
                    message: "无法读取第 \(index + 1) 张截图的内容区域"
                ))
                continue
            }
            guard let match = bestMatch(base: baseGray, next: nextGray, config: config) else {
                pairs.append(PairAlignment(
                    baseIndex: baseIndex, currentIndex: index, status: .noOverlap,
                    shift: nil, overlap: nil, confidence: nil, residual: nil, margin: nil,
                    message: "画面高度不足以计算重叠区域"
                ))
                continue
            }

            if match.shift <= config.duplicateShiftThreshold,
               match.residual <= config.duplicateResidualThreshold {
                duplicates.append(index)
                pairs.append(PairAlignment(
                    baseIndex: baseIndex, currentIndex: index, status: .duplicate,
                    shift: match.shift, overlap: match.overlap, confidence: match.confidence,
                    residual: match.residual, margin: match.margin,
                    message: "与上一张有效截图几乎相同，已自动跳过"
                ))
                continue
            }

            if match.accepted {
                steps.append(AlignmentStep(
                    fromIndex: baseIndex, toIndex: index, shift: match.shift, confidence: match.confidence
                ))
                let percent = Int((match.confidence * 100).rounded())
                pairs.append(PairAlignment(
                    baseIndex: baseIndex, currentIndex: index, status: .aligned,
                    shift: match.shift, overlap: match.overlap, confidence: match.confidence,
                    residual: match.residual, margin: match.margin,
                    message: "已唯一对齐：重叠 \(match.overlap) px，置信度 \(percent)%"
                ))
                totalHeight += match.shift
                usedIndices.append(index)
                baseIndex = index
                baseGray = nextGray
                continue
            }

            // A reversed pair can still align perfectly after swapping the two images.
            if let reversed = bestMatch(base: nextGray, next: baseGray, config: config),
               reversed.accepted,
               reversed.shift > config.duplicateShiftThreshold {
                pairs.append(PairAlignment(
                    baseIndex: baseIndex, currentIndex: index, status: .backward,
                    shift: reversed.shift, overlap: reversed.overlap, confidence: reversed.confidence,
                    residual: reversed.residual, margin: reversed.margin,
                    message: "第 \(index + 1) 张看起来应该排在第 \(baseIndex + 1) 张之前，请调整顺序"
                ))
                continue
            }

            // "Ambiguous" means a visually plausible match exists but several
            // positions are almost equally good. If even the best residual is
            // outside the accepted quality bound, this is simply unrelated content.
            let looksAmbiguous = match.residual <= config.maxResidual
                && match.margin < config.minimumMargin
            if looksAmbiguous {
                pairs.append(PairAlignment(
                    baseIndex: baseIndex, currentIndex: index, status: .ambiguous,
                    shift: match.shift, overlap: match.overlap, confidence: match.confidence,
                    residual: match.residual, margin: match.margin,
                    message: "发现多个同样合理的对齐位置，无法保证唯一，请调整相邻截图的重叠内容"
                ))
            } else {
                pairs.append(PairAlignment(
                    baseIndex: baseIndex, currentIndex: index, status: .noOverlap,
                    shift: match.shift, overlap: match.overlap, confidence: match.confidence,
                    residual: match.residual, margin: match.margin,
                    message: "没有找到足够可靠的重叠区域，可能滚动过远、顺序有误或画面发生了变化"
                ))
            }
        }

        return StitchPlan(
            width: width,
            height: contentHeight,
            crop: clamped,
            steps: steps,
            pairs: pairs,
            duplicates: duplicates,
            usedIndices: usedIndices,
            totalHeight: totalHeight,
            fatalMessage: nil
        )
    }

    // MARK: - Matching

    private static func bestMatch(
        base: GrayImage,
        next: GrayImage,
        config: StitchConfiguration
    ) -> RawMatch? {
        guard base.width == next.width, base.height == next.height,
              base.width >= 8, base.height >= 24 else {
            return nil
        }
        let fullHeight = base.height
        let fullWidth = base.width
        let minOverlapFull = max(4, Int((Double(fullHeight) * config.minimumOverlapFraction).rounded(.down)))
        let maxShiftFull = fullHeight - minOverlapFull
        guard maxShiftFull >= 1 else { return nil }
        let retain = min(1.0, max(0.3, config.retainedBandFraction))
        let supportLimit = max(1, config.candidateLimit)

        // Stage 1: exhaustive coarse search.
        let coarseWidth = max(16, config.coarseWidth)
        let baseCoarse = base.resized(toWidth: coarseWidth)
        let nextCoarse = next.resized(toWidth: coarseWidth)
        guard baseCoarse.height == nextCoarse.height, baseCoarse.height >= 12 else { return nil }
        let hC = baseCoarse.height
        let minOverlapC = max(4, Int((Double(hC) * config.minimumOverlapFraction).rounded(.down)))
        let maxShiftC = hC - minOverlapC
        guard maxShiftC >= 1 else { return nil }
        let structA_C = baseCoarse.structureMap()
        let structB_C = nextCoarse.structureMap()
        var coarseCosts = [Double](repeating: .infinity, count: maxShiftC + 1)
        for shift in 0...maxShiftC {
            // Stage costs must stay in the coordinate space of the rasters being compared.
            if let value = cost(base: structA_C, next: structB_C, shift: shift, retain: retain) {
                coarseCosts[shift] = value
            }
        }
        let minSeparationC = max(2, min(hC / 18, max(1, maxShiftC / 4)))
        let coarseCandidates = localMinima(
            coarseCosts, limit: supportLimit, minSeparation: minSeparationC
        )
        guard !coarseCandidates.isEmpty else { return nil }

        // Stage 2: refine every coarse minimum at medium resolution.
        let mediumWidth = max(coarseWidth + 8, config.mediumWidth)
        let baseMedium = base.resized(toWidth: mediumWidth)
        let nextMedium = next.resized(toWidth: mediumWidth)
        guard baseMedium.height == nextMedium.height else { return nil }
        let hM = baseMedium.height
        let minOverlapM = max(4, Int((Double(hM) * config.minimumOverlapFraction).rounded(.down)))
        let maxShiftM = hM - minOverlapM
        guard maxShiftM >= 1 else { return nil }
        let ratioCM = Double(hM) / Double(hC)
        let radiusM = max(3, Int(ceil(ratioCM * 2.0)) + 1)
        let structA_M = baseMedium.structureMap()
        let structB_M = nextMedium.structureMap()
        var refinedMedium: [(shift: Int, cost: Double)] = []
        for candidate in coarseCandidates {
            let center = Int((Double(candidate.shift) * ratioCM).rounded())
            let lower = max(1, center - radiusM)
            let upper = min(maxShiftM, center + radiusM)
            guard lower <= upper else { continue }
            for shift in lower...upper {
                if let value = cost(base: structA_M, next: structB_M, shift: shift, retain: retain) {
                    refinedMedium.append((shift, value))
                }
            }
        }
        let minSeparationM = max(2, hM / 80)
        let mediumCandidates = distinct(sorted: refinedMedium, minSeparation: minSeparationM, limit: supportLimit)
        guard !mediumCandidates.isEmpty else { return nil }

        // Stage 3: refine at full resolution and compare the best two true valleys.
        let ratioMF = Double(fullHeight) / Double(hM)
        let radiusF = max(4, Int(ceil(ratioMF * 2.0)) + 2)
        let structA_F = base.structureMap()
        let structB_F = next.structureMap()
        var refinedFull: [(shift: Int, cost: Double)] = []
        for candidate in mediumCandidates {
            let center = Int((Double(candidate.shift) * ratioMF).rounded())
            let lower = max(1, center - radiusF)
            let upper = min(maxShiftFull, center + radiusF)
            guard lower <= upper else { continue }
            for shift in lower...upper {
                if let value = cost(base: structA_F, next: structB_F, shift: shift, retain: retain) {
                    refinedFull.append((shift, value))
                }
            }
        }
        let minSeparationF = max(2, fullHeight / 400)
        let fullCandidates = distinct(sorted: refinedFull, minSeparation: minSeparationF, limit: supportLimit)
        guard let best = fullCandidates.first else { return nil }

        let margin: Double
        if fullCandidates.count > 1 {
            margin = fullCandidates[1].cost - best.cost
        } else {
            // A single distinct valley is unambiguous, but still has to clear the
            // caller's minimum-margin policy (which tests and presets may tighten).
            margin = config.marginForFullConfidence
        }
        let residual = best.cost
        let overlap = fullHeight - best.shift
        let quality: Double
        if config.maxResidual > 0 {
            quality = max(0, min(1, 1 - residual / config.maxResidual))
        } else {
            quality = residual == 0 ? 1 : 0
        }
        let marginScore: Double
        if config.marginForFullConfidence > 0 {
            marginScore = max(0, min(1, margin / config.marginForFullConfidence))
        } else {
            marginScore = margin >= config.minimumMargin ? 1 : 0
        }
        let confidence = max(0, min(1, quality * (0.4 + 0.6 * marginScore)))
        let accepted = residual <= config.maxResidual
            && margin >= config.minimumMargin
            && quality > 0.05
        return RawMatch(
            shift: best.shift,
            overlap: overlap,
            residual: residual,
            margin: margin,
            confidence: accepted ? confidence : min(confidence, 0.99),
            accepted: accepted
        )
    }

    /// Mean absolute difference on horizontal edge bands, averaging only the best
    /// fraction of bands so a small fixed/dynamic overlay cannot hide the real match.
    private static func cost(
        base: GrayImage,
        next: GrayImage,
        shift: Int,
        retain: Double
    ) -> Double? {
        guard base.width == next.width, base.height == next.height else { return nil }
        let width = base.width
        let height = base.height
        guard shift >= 0, shift < height, width > 0 else { return nil }
        let overlap = height - shift
        let preferredBand = max(2, min(8, height / 120))
        let band = max(1, min(preferredBand, overlap))
        let bandCount = overlap / band
        guard bandCount > 0 else { return nil }

        var bandCosts: [Double] = []
        bandCosts.reserveCapacity(bandCount)
        base.pixels.withUnsafeBufferPointer { a in
            next.pixels.withUnsafeBufferPointer { b in
                for bandIndex in 0..<bandCount {
                    let nextStart = bandIndex * band
                    let baseStart = shift + nextStart
                    var sum = 0
                    for row in 0..<band {
                        let aOffset = (baseStart + row) * width
                        let bOffset = (nextStart + row) * width
                        for x in 0..<width {
                            let difference = Int(a[aOffset + x]) - Int(b[bOffset + x])
                            sum += difference >= 0 ? difference : -difference
                        }
                    }
                    bandCosts.append(Double(sum) / Double(width * band))
                }
            }
        }
        let sorted = bandCosts.sorted()
        let keep = max(1, Int((Double(sorted.count) * retain).rounded(.down)))
        var total = 0.0
        for index in 0..<keep { total += sorted[index] }
        return total / Double(keep)
    }

    private static func localMinima(
        _ costs: [Double],
        limit: Int,
        minSeparation: Int
    ) -> [(shift: Int, cost: Double)] {
        var candidates: [(shift: Int, cost: Double)] = []
        for index in costs.indices {
            let value = costs[index]
            guard value.isFinite else { continue }
            let left = index > 0 ? costs[index - 1] : .infinity
            let right = index < costs.count - 1 ? costs[index + 1] : .infinity
            let leftOK = !left.isFinite || value <= left
            let rightOK = !right.isFinite || value <= right
            if leftOK && rightOK {
                candidates.append((index, value))
            }
        }
        return pickDistinct(from: candidates, minSeparation: minSeparation, limit: limit)
    }

    private static func distinct(
        sorted candidates: [(shift: Int, cost: Double)],
        minSeparation: Int,
        limit: Int
    ) -> [(shift: Int, cost: Double)] {
        pickDistinct(from: candidates, minSeparation: minSeparation, limit: limit)
    }

    private static func pickDistinct(
        from candidates: [(shift: Int, cost: Double)],
        minSeparation: Int,
        limit: Int
    ) -> [(shift: Int, cost: Double)] {
        let ordered = candidates.sorted {
            if $0.cost == $1.cost { return $0.shift < $1.shift }
            return $0.cost < $1.cost
        }
        var picked: [(shift: Int, cost: Double)] = []
        for candidate in ordered {
            if picked.allSatisfy({ abs($0.shift - candidate.shift) >= minSeparation }) {
                picked.append(candidate)
                if picked.count >= limit { break }
            }
        }
        return picked
    }

    private static func failurePlan(
        width: Int = 0,
        height: Int = 0,
        crop: CropInsets = .zero,
        message: String
    ) -> StitchPlan {
        StitchPlan(
            width: width,
            height: height,
            crop: crop,
            steps: [],
            pairs: [],
            duplicates: [],
            usedIndices: [],
            totalHeight: 0,
            fatalMessage: message
        )
    }

    // MARK: - Rendering

    static func scaledDimensions(width: Int, height: Int, totalHeight: Int, maxPixels: Int) -> (width: Int, height: Int) {
        guard width > 0, totalHeight > 0 else { return (0, 0) }
        let pixels = Double(width) * Double(totalHeight)
        let budget = Double(max(1, maxPixels))
        let scale = pixels > budget ? sqrt(budget / pixels) : 1.0
        let scaledWidth = max(1, Int((Double(width) * scale).rounded(.down)))
        let scaledHeight = max(1, Int((Double(totalHeight) * scale).rounded(.down)))
        return (scaledWidth, scaledHeight)
    }

    static func render(
        plan: StitchPlan,
        loader: (Int) throws -> CGImage,
        maxPixels: Int = 28_000_000
    ) -> CGImage? {
        guard plan.isExportable,
              plan.width > 0, plan.height > 0, plan.totalHeight > 0,
              let firstIndex = plan.usedIndices.first else {
            return nil
        }
        let sourceWidth = plan.width
        let crop = plan.crop
        let contentHeight = plan.height
        let totalHeight = plan.totalHeight
        let dimensions = scaledDimensions(
            width: sourceWidth, height: contentHeight, totalHeight: totalHeight, maxPixels: maxPixels
        )
        let outputWidth = dimensions.width
        let outputHeight = dimensions.height
        guard outputWidth > 0, outputHeight > 0 else { return nil }
        let colorSpace = CGColorSpace(name: CGColorSpace.displayP3) ?? CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil,
            width: outputWidth,
            height: outputHeight,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else {
            return nil
        }
        context.interpolationQuality = .high
        let scale = Double(outputWidth) / Double(sourceWidth)
        return finishRender(
            plan: plan, loader: loader, context: context,
            firstIndex: firstIndex, crop: crop, contentHeight: contentHeight,
            totalHeight: totalHeight, outputWidth: outputWidth, outputHeight: outputHeight,
            scale: scale
        )
    }

    private static func finishRender(
        plan: StitchPlan,
        loader: (Int) throws -> CGImage,
        context: CGContext,
        firstIndex: Int,
        crop: CropInsets,
        contentHeight: Int,
        totalHeight: Int,
        outputWidth: Int,
        outputHeight: Int,
        scale: Double
    ) -> CGImage? {
        let sourceWidth = plan.width
        guard let firstImage = try? loader(firstIndex),
              let firstContent = firstImage.cropping(
                to: CGRect(x: 0, y: crop.top, width: sourceWidth, height: contentHeight)
              ) else {
            return nil
        }
        let firstEnd = min(outputHeight, max(1, Int((Double(contentHeight) * scale).rounded())))
        drawStrip(
            firstContent, destinationTop: 0, destinationBottom: firstEnd,
            width: outputWidth, canvasHeight: outputHeight, in: context
        )
        var cursor = contentHeight
        for step in plan.steps {
            guard let image = try? loader(step.toIndex) else { return nil }
            let stripRect = CGRect(
                x: 0,
                y: crop.top + contentHeight - step.shift,
                width: sourceWidth,
                height: step.shift
            )
            guard let strip = image.cropping(to: stripRect) else { return nil }
            let destinationTop = min(outputHeight, max(0, Int((Double(cursor) * scale).rounded())))
            cursor += step.shift
            let destinationBottom = min(outputHeight, max(destinationTop, Int((Double(cursor) * scale).rounded())))
            drawStrip(
                strip, destinationTop: destinationTop, destinationBottom: destinationBottom,
                width: outputWidth, canvasHeight: outputHeight, in: context
            )
        }
        return context.makeImage()
    }

    private static func drawStrip(
        _ image: CGImage,
        destinationTop: Int,
        destinationBottom: Int,
        width: Int,
        canvasHeight: Int,
        in context: CGContext
    ) {
        let height = destinationBottom - destinationTop
        guard height > 0 else { return }
        // CoreGraphics contexts are y-up while pixel row zero is the top row.
        let rect = CGRect(
            x: 0,
            y: canvasHeight - destinationBottom,
            width: width,
            height: height
        )
        context.draw(image, in: rect)
    }
}
