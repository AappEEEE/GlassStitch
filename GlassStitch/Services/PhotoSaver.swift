import Foundation
import CoreGraphics
import ImageIO
import Photos

enum StitchExportError: LocalizedError {
    case notReady(String)
    case renderFailed
    case destinationFailed
    case permissionDenied
    case saveFailed(String)

    var errorDescription: String? {
        switch self {
        case .notReady(let reason):
            return reason
        case .renderFailed:
            return "无法合成图片，请返回检查截图或减少图片数量"
        case .destinationFailed:
            return "无法创建导出文件"
        case .permissionDenied:
            return "没有相册写入权限，请在系统设置中允许 GlassStitch 添加照片"
        case .saveFailed(let reason):
            return reason
        }
    }
}

enum ImageExporter {
    static func write(cgImage: CGImage, format: ExportFormat, to url: URL) throws {
        guard let destination = CGImageDestinationCreateWithURL(
            url as CFURL,
            format.utiType.identifier as CFString,
            1,
            nil
        ) else {
            throw StitchExportError.destinationFailed
        }
        var properties: [CFString: Any] = [:]
        if let quality = format.compressionQuality {
            properties[kCGImageDestinationLossyCompressionQuality] = quality
        }
        CGImageDestinationAddImage(destination, cgImage, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw StitchExportError.destinationFailed
        }
    }
}

enum PhotoSaver {
    static func saveToPhotos(fileURL: URL) async throws {
        let status = await requestAddAuthorization()
        guard status == .authorized || status == .limited else {
            throw StitchExportError.permissionDenied
        }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                let request = PHAssetCreationRequest.forAsset()
                let options = PHAssetResourceCreationOptions()
                options.shouldMoveFile = false
                request.addResource(with: .photo, fileURL: fileURL, options: options)
            } completionHandler: { success, error in
                if success {
                    continuation.resume()
                } else {
                    let reason = error?.localizedDescription ?? "未知错误"
                    continuation.resume(throwing: StitchExportError.saveFailed(reason))
                }
            }
        }
    }

    private static func requestAddAuthorization() async -> PHAuthorizationStatus {
        await withCheckedContinuation { continuation in
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                continuation.resume(returning: status)
            }
        }
    }
}
