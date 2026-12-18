import SwiftUI

struct ExportSheet: View {
    @ObservedObject var store: StitchStore
    @Environment(\.dismiss) private var dismiss

    @State private var format: ExportFormat = .png
    @State private var exportedFile: ExportedFile?
    @State private var errorMessage: String?
    @State private var isRendering = true
    @State private var isSaving = false
    @State private var didSave = false
    @State private var saveError: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                GlassEffectContainer(spacing: 18) {
                    VStack(spacing: 18) {
                        formatCard
                        outputCard
                        if let file = exportedFile {
                            actionCard(file)
                        }
                        if let errorMessage {
                            errorCard(errorMessage)
                        }
                        if let saveError {
                            errorCard("保存到相册失败：\(saveError)")
                        }
                    }
                }
                .padding(16)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("导出长图")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
        .task(id: format) {
            await renderExport()
        }
    }

    private var formatCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("输出格式")
                .font(.headline)
            Picker("输出格式", selection: $format) {
                ForEach(ExportFormat.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            Text(format.detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .glassCard(cornerRadius: 28, padding: 18)
    }

    private var outputCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("生成结果")
                    .font(.headline)
                Spacer()
                if isRendering {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel("正在生成")
                }
            }
            if isRendering {
                Text("正在本机合成并编码，长图可能需要几秒。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let file = exportedFile {
                HStack(spacing: 16) {
                    metric(title: "输出尺寸", value: "\(file.width) × \(file.height) px")
                    Divider()
                        .frame(height: 34)
                    metric(
                        title: "文件大小",
                        value: ByteCountFormatter.string(fromByteCount: file.byteCount, countStyle: .file)
                    )
                }
                if file.wasScaled {
                    Label(
                        "为控制内存，输出宽度已从 \(file.originalWidth) px 自动缩放；原截图不受影响。",
                        systemImage: "info.circle"
                    )
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            } else if errorMessage == nil {
                Text("尚未生成文件。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .glassCard(cornerRadius: 28, padding: 18)
    }

    private func metric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
        }
    }

    private func actionCard(_ file: ExportedFile) -> some View {
        GlassEffectContainer(spacing: 12) {
            VStack(spacing: 12) {
                ShareLink(item: file.url) {
                    Label("分享 / 存储到文件", systemImage: "square.and.arrow.up")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)

                Button {
                    Task { await saveToPhotos(file) }
                } label: {
                    HStack(spacing: 8) {
                        if isSaving {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: didSave ? "checkmark.circle.fill" : "photo.badge.plus")
                        }
                        Text(didSave ? "已保存到相册" : "保存到相册")
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glass)
                .controlSize(.large)
                .disabled(isSaving || didSave)
            }
        }
    }

    private func errorCard(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .glassCard(cornerRadius: 24, padding: 16)
    }

    @MainActor
    private func renderExport() async {
        isRendering = true
        exportedFile = nil
        errorMessage = nil
        saveError = nil
        didSave = false
        isSaving = false
        do {
            let file = try await store.export(format: format)
            guard !Task.isCancelled else { return }
            exportedFile = file
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = error.localizedDescription
        }
        if !Task.isCancelled {
            isRendering = false
        }
    }

    @MainActor
    private func saveToPhotos(_ file: ExportedFile) async {
        isSaving = true
        saveError = nil
        do {
            try await store.saveToPhotos(url: file.url)
            didSave = true
        } catch {
            saveError = error.localizedDescription
        }
        isSaving = false
    }
}
