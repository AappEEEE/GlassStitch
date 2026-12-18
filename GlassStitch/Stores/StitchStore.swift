import Foundation
import Combine
import UIKit
import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

@MainActor
final class StitchStore: ObservableObject {
    @Published private(set) var items: [ImportedImage] = []
    @Published private(set) var plan: StitchPlan = .empty
    @Published private(set) var previewImage: UIImage?
    @Published private(set) var isAnalyzing = false
    @Published private(set) var isImporting = false
    @Published private(set) var crop: CropInsets = .zero
    @Published private(set) var suggestedCrop: CropInsets = .zero
    @Published var toast: ToastMessage?

    private struct AnalysisOutput: @unchecked Sendable {
        let plan: StitchPlan
        let previewCG: CGImage?
    }

    private var cropManuallyAdjusted = false
    private var alignTask: Task<Void, Never>?
    private var analysisGeneration = 0
    private var lastPastedChangeCount: Int?
    private let exportDirectory: URL

    init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        exportDirectory = base.appendingPathComponent("GlassStitchExports", isDirectory: true)
    }

    // MARK: - Import

    func importPhotos(_ selections: [PhotosPickerItem]) {
        guard !selections.isEmpty else { return }
        isImporting = true
        Task { [weak self] in
            var imported: [ImportedImage] = []
            var failures = 0
            for item in selections {
                do {
                    if let data = try await item.loadTransferable(type: Data.self),
                       let image = ImportedImageFactory.make(data: data, source: .photos) {
                        imported.append(image)
                    } else {
                        failures += 1
                    }
                } catch {
                    failures += 1
                }
            }
            guard let self else { return }
            self.isImporting = false
            self.appendImported(imported, failures: failures, sourceName: "相册")
        }
    }

    func importFiles(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            let nsError = error as NSError
            if !(nsError.domain == NSCocoaErrorDomain && nsError.code == NSUserCancelledError) {
                showToast("文件选择失败：\(error.localizedDescription)", style: .error)
            }
        case .success(let urls):
            guard !urls.isEmpty else { return }
            isImporting = true
            Task { [weak self] in
                var imported: [ImportedImage] = []
                var failures = 0
                for url in urls {
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer {
                        if scoped { url.stopAccessingSecurityScopedResource() }
                    }
                    do {
                        let data = try Data(contentsOf: url)
                        if let image = ImportedImageFactory.make(data: data, source: .files) {
                            imported.append(image)
                        } else {
                            failures += 1
                        }
                    } catch {
                        failures += 1
                    }
                }
                guard let self else { return }
                self.isImporting = false
                self.appendImported(imported, failures: failures, sourceName: "文件")
            }
        }
    }

    /// Reads a screenshot placed on the clipboard by "Copy and Delete".
    /// Repeated taps on the same clipboard revision do not add the same image twice.
    func pasteFromClipboard() {
        let board = UIPasteboard.general
        guard board.hasImages else {
            showToast("剪贴板里没有图片", style: .info)
            return
        }
        if let last = lastPastedChangeCount, last == board.changeCount {
            showToast("这张剪贴板图片已经添加过了", style: .info)
            return
        }
        let images = board.images ?? []
        guard !images.isEmpty else {
            showToast("剪贴板里没有可读取的图片", style: .error)
            return
        }
        lastPastedChangeCount = board.changeCount
        var imported: [ImportedImage] = []
        var failures = 0
        for image in images {
            if let converted = ImportedImageFactory.make(uiImage: image, source: .paste) {
                imported.append(converted)
            } else {
                failures += 1
            }
        }
        appendImported(imported, failures: failures, sourceName: "剪贴板")
    }

    private func appendImported(_ newItems: [ImportedImage], failures: Int, sourceName: String) {
        guard !newItems.isEmpty else {
            if failures > 0 { showToast("有 \(failures) 张图片无法读取", style: .error) }
            return
        }
        let wasEmpty = items.isEmpty
        items.append(contentsOf: newItems)
        suggestedCrop = CropAdvisor.suggest(images: items)
        if !cropManuallyAdjusted, let first = items.first {
            crop = suggestedCrop.clamped(forHeight: first.pixelHeight)
        }
        if wasEmpty {
            plan = .empty
            previewImage = nil
        }
        scheduleAnalysis()
        if failures > 0 {
            showToast("已添加 \(newItems.count) 张，\(failures) 张无法读取", style: .error)
        } else {
            showToast("已从\(sourceName)添加 \(newItems.count) 张截图", style: .success)
        }
    }

    // MARK: - Editing

    func removeImage(id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items.remove(at: index)
        lastPastedChangeCount = nil
        itemsDidChange()
    }

    func removeAll() {
        guard !items.isEmpty else { return }
        items.removeAll()
        lastPastedChangeCount = nil
        itemsDidChange()
    }

    func moveImage(id: UUID, by offset: Int) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        let destination = index + offset
        guard items.indices.contains(destination) else { return }
        items.swapAt(index, destination)
        itemsDidChange()
    }

    /// Drag-and-drop reorder: insert the dragged item directly before the drop target.
    func moveImage(id: UUID, before targetID: UUID) {
        guard id != targetID,
              let fromIndex = items.firstIndex(where: { $0.id == id }) else {
            return
        }
        let moved = items.remove(at: fromIndex)
        if let targetIndex = items.firstIndex(where: { $0.id == targetID }) {
            items.insert(moved, at: min(targetIndex, items.count))
        } else {
            items.insert(moved, at: min(fromIndex, items.count))
        }
        itemsDidChange()
    }

    private func itemsDidChange() {
        if items.isEmpty {
            crop = .zero
            suggestedCrop = .zero
            cropManuallyAdjusted = false
            lastPastedChangeCount = nil
            alignTask?.cancel()
            analysisGeneration += 1
            isAnalyzing = false
            plan = .empty
            previewImage = nil
            return
        }
        suggestedCrop = CropAdvisor.suggest(images: items)
        if !cropManuallyAdjusted, let first = items.first {
            crop = suggestedCrop.clamped(forHeight: first.pixelHeight)
        }
        scheduleAnalysis()
    }

    func applyCrop(_ newCrop: CropInsets) {
        guard let first = items.first else { return }
        crop = newCrop.clamped(forHeight: first.pixelHeight)
        cropManuallyAdjusted = true
        scheduleAnalysis()
    }

    // MARK: - Analysis

    private func scheduleAnalysis() {
        alignTask?.cancel()
        guard !items.isEmpty else {
            plan = .empty
            previewImage = nil
            isAnalyzing = false
            return
        }
        analysisGeneration += 1
        let generation = analysisGeneration
        let dataList = items.map(\.data)
        let requestedCrop = crop
        isAnalyzing = true
        alignTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: 80_000_000)
            } catch {
                return
            }
            let output = await Task.detached(priority: .userInitiated) { () -> AnalysisOutput in
                let loader = ImageLoader(dataList: dataList)
                let result = StitchEngine.plan(
                    imageCount: dataList.count,
                    crop: requestedCrop,
                    loader: { try loader.load($0) }
                )
                var previewCG: CGImage?
                if result.isExportable {
                    previewCG = StitchEngine.render(
                        plan: result,
                        loader: { try loader.load($0) },
                        maxPixels: 8_000_000
                    )
                }
                return AnalysisOutput(plan: result, previewCG: previewCG)
            }.value
            guard let self else { return }
            guard !Task.isCancelled, self.analysisGeneration == generation else { return }
            self.plan = output.plan
            self.previewImage = output.previewCG.map { UIImage(cgImage: $0) }
            self.isAnalyzing = false
        }
    }

    // MARK: - Export

    func export(format: ExportFormat) async throws -> ExportedFile {
        let snapshot = plan
        guard snapshot.isExportable else {
            throw StitchExportError.notReady(snapshot.fatalMessage ?? "拼接结果尚未通过校验，不能导出")
        }
        let dataList = items.map(\.data)
        let directory = exportDirectory
        return try await Task.detached(priority: .userInitiated) { () throws -> ExportedFile in
            let loader = ImageLoader(dataList: dataList)
            guard let cgImage = StitchEngine.render(
                plan: snapshot,
                loader: { try loader.load($0) },
                maxPixels: 28_000_000
            ) else {
                throw StitchExportError.renderFailed
            }
            let fileManager = FileManager.default
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyyMMdd-HHmmss"
            let suffix = UUID().uuidString.prefix(4)
            let name = "GlassStitch-\(formatter.string(from: Date()))-\(suffix).\(format.fileExtension)"
            let url = directory.appendingPathComponent(name)
            try? fileManager.removeItem(at: url)
            try ImageExporter.write(cgImage: cgImage, format: format, to: url)
            let attributes = try fileManager.attributesOfItem(atPath: url.path)
            let byteCount = (attributes[.size] as? NSNumber)?.int64Value ?? 0
            return ExportedFile(
                url: url,
                width: cgImage.width,
                height: cgImage.height,
                originalWidth: snapshot.width,
                originalHeight: snapshot.totalHeight,
                byteCount: byteCount,
                format: format
            )
        }.value
    }

    func saveToPhotos(url: URL) async throws {
        try await PhotoSaver.saveToPhotos(fileURL: url)
    }

    // MARK: - Toast

    func showToast(_ text: String, style: ToastMessage.Style = .info) {
        let message = ToastMessage(text: text, style: style)
        toast = message
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard let self else { return }
            if self.toast?.id == message.id {
                self.toast = nil
            }
        }
    }
}
