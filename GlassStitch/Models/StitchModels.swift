import Foundation
import CoreGraphics
import UIKit
import UniformTypeIdentifiers

enum ImportSource: String, Sendable {
    case photos
    case files
    case paste
}

struct ImportedImage: Identifiable {
    let id: UUID
    let data: Data
    let pixelWidth: Int
    let pixelHeight: Int
    let thumbnail: UIImage
    let source: ImportSource
    let addedAt: Date

    init(
        id: UUID = UUID(),
        data: Data,
        pixelWidth: Int,
        pixelHeight: Int,
        thumbnail: UIImage,
        source: ImportSource,
        addedAt: Date = Date()
    ) {
        self.id = id
        self.data = data
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.thumbnail = thumbnail
        self.source = source
        self.addedAt = addedAt
    }
}

struct CropInsets: Equatable, Hashable, Sendable {
    var top: Int
    var bottom: Int

    static let zero = CropInsets(top: 0, bottom: 0)

    var total: Int { top + bottom }

    /// Keeps at least 40% of the screenshot height and never accepts negative values.
    func clamped(forHeight height: Int) -> CropInsets {
        guard height > 0 else { return .zero }
        let maxTotal = Int(Double(height) * 0.60)
        var t = Swift.min(Swift.max(top, 0), maxTotal)
        var b = Swift.min(Swift.max(bottom, 0), maxTotal)
        if t + b > maxTotal {
            b = maxTotal - t
        }
        t = Swift.min(Swift.max(t, 0), maxTotal)
        b = Swift.min(Swift.max(b, 0), maxTotal)
        return CropInsets(top: t, bottom: b)
    }
}

enum PairAlignmentStatus: String, Equatable, Sendable {
    case aligned
    case duplicate
    case noOverlap
    case ambiguous
    case resolutionMismatch
    case backward
    case invalid
}

struct PairAlignment: Identifiable, Equatable, Sendable {
    let baseIndex: Int
    let currentIndex: Int
    let status: PairAlignmentStatus
    let shift: Int?
    let overlap: Int?
    let confidence: Double?
    let residual: Double?
    let margin: Double?
    let message: String

    var id: String { "\(baseIndex)-\(currentIndex)" }
}

struct AlignmentStep: Equatable, Sendable {
    let fromIndex: Int
    let toIndex: Int
    let shift: Int
    let confidence: Double
}

struct StitchPlan: Equatable, Sendable {
    let width: Int
    let height: Int
    let crop: CropInsets
    let steps: [AlignmentStep]
    let pairs: [PairAlignment]
    let duplicates: [Int]
    let usedIndices: [Int]
    let totalHeight: Int
    let fatalMessage: String?

    static let empty = StitchPlan(
        width: 0,
        height: 0,
        crop: .zero,
        steps: [],
        pairs: [],
        duplicates: [],
        usedIndices: [],
        totalHeight: 0,
        fatalMessage: nil
    )

    var blockingPairs: [PairAlignment] {
        pairs.filter { pair in
            pair.status != .aligned && pair.status != .duplicate
        }
    }

    var isExportable: Bool {
        fatalMessage == nil &&
        width > 0 &&
        height > 0 &&
        totalHeight > 0 &&
        !usedIndices.isEmpty &&
        blockingPairs.isEmpty
    }
}

enum ExportFormat: String, CaseIterable, Identifiable, Sendable {
    case png
    case heic
    case jpeg

    var id: String { rawValue }

    var title: String {
        switch self {
        case .png: return "PNG"
        case .heic: return "HEIC"
        case .jpeg: return "JPEG"
        }
    }

    var detail: String {
        switch self {
        case .png: return "无损压缩，文字边缘最干净，文件体积最大。"
        case .heic: return "高压缩率，画质接近原图，体积通常更小。"
        case .jpeg: return "兼容性最好，适合发给其他设备或应用。"
        }
    }

    var fileExtension: String {
        switch self {
        case .png: return "png"
        case .heic: return "heic"
        case .jpeg: return "jpeg"
        }
    }

    var utiType: UTType {
        switch self {
        case .png: return .png
        case .heic: return .heic
        case .jpeg: return .jpeg
        }
    }

    /// PNG stays lossless. HEIC / JPEG encode at near-original quality.
    var compressionQuality: Double? {
        switch self {
        case .png: return nil
        case .heic: return 0.94
        case .jpeg: return 0.96
        }
    }
}

struct ExportedFile: Sendable {
    let url: URL
    let width: Int
    let height: Int
    let originalWidth: Int
    let originalHeight: Int
    let byteCount: Int64
    let format: ExportFormat

    var wasScaled: Bool {
        width < originalWidth || height < originalHeight
    }
}

struct ToastMessage: Identifiable, Equatable {
    enum Style: Equatable {
        case success
        case info
        case error
    }

    let id: UUID
    let text: String
    let style: Style

    init(id: UUID = UUID(), text: String, style: Style) {
        self.id = id
        self.text = text
        self.style = style
    }
}
