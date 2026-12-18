import Foundation
import ImageIO
import UIKit

enum ImageDecoder {
    struct Metadata: Equatable, Sendable {
        let pixelWidth: Int
        let pixelHeight: Int
        let orientation: Int
    }

    static func metadata(from data: Data) -> Metadata? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return metadata(from: source)
    }

    private static func metadata(from source: CGImageSource) -> Metadata? {
        guard
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue,
            let height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue,
            width > 0,
            height > 0
        else {
            return nil
        }
        let orientation = (properties[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1
        let swapsAxes = (5...8).contains(orientation)
        return Metadata(
            pixelWidth: swapsAxes ? height : width,
            pixelHeight: swapsAxes ? width : height,
            orientation: orientation
        )
    }

    /// Produces an orientation-normalized CGImage. Passing nil keeps every source pixel;
    /// passing a maxPixelSize lets ImageIO downsample while decoding, which keeps thumbnails cheap.
    static func cgImage(from data: Data, maxPixelSize: Int? = nil) -> CGImage? {
        guard
            let source = CGImageSourceCreateWithData(data as CFData, nil),
            let metadata = metadata(from: source)
        else {
            return nil
        }
        let longest = max(metadata.pixelWidth, metadata.pixelHeight)
        let limit = max(1, min(maxPixelSize ?? longest, longest))
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: limit
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    static func thumbnail(from data: Data, maxPixelSize: Int = 360) -> UIImage? {
        guard let cgImage = cgImage(from: data, maxPixelSize: maxPixelSize) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

enum ImportedImageFactory {
    static func make(data: Data, source: ImportSource) -> ImportedImage? {
        guard
            let metadata = ImageDecoder.metadata(from: data),
            let thumbnail = ImageDecoder.cgImage(from: data, maxPixelSize: 440)
        else {
            return nil
        }
        return ImportedImage(
            data: data,
            pixelWidth: metadata.pixelWidth,
            pixelHeight: metadata.pixelHeight,
            thumbnail: UIImage(cgImage: thumbnail),
            source: source
        )
    }

    static func make(uiImage: UIImage, source: ImportSource) -> ImportedImage? {
        let normalized = normalized(uiImage)
        guard let data = normalized.pngData() else { return nil }
        return make(data: data, source: source)
    }

    /// Redraws non-up images so UIKit's orientation is baked into the pixels before encoding.
    static func normalized(_ image: UIImage) -> UIImage {
        guard image.imageOrientation != .up else { return image }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = image.scale
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }
}
