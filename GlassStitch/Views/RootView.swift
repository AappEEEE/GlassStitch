import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

enum ImportKind {
    case photos
    case files
    case paste
}

@MainActor
struct RootView: View {
    @StateObject private var store = StitchStore()
    @State private var showPhotosPicker = false
    @State private var photoSelection: [PhotosPickerItem] = []
    @State private var showFileImporter = false
    @State private var showCropSheet = false
    @State private var showExportSheet = false
    @State private var showInfoSheet = false
    @State private var showPreview = false
    @State private var showImportOptions = false
    @State private var pendingImport: ImportKind?

    var body: some View {
        ZStack {
            AppBackground()

            NavigationStack {
                ScrollView {
                    VStack(spacing: 18) {
                        if store.items.isEmpty {
                            EmptyStateView(
                                onPhotos: { showPhotosPicker = true },
                                onFiles: { showFileImporter = true },
                                onPaste: { store.pasteFromClipboard() }
                            )
                        } else {
                            WorkbenchView(store: store, onPreview: { showPreview = true })
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
                }
                .scrollIndicators(.hidden)
                .navigationTitle("GlassStitch")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if !store.items.isEmpty {
                        ToolbarItem(placement: .topBarLeading) {
                            Menu {
                                Button {
                                    showImportOptions = true
                                } label: {
                                    Label("添加截图", systemImage: "plus")
                                }
                                Button(role: .destructive) {
                                    store.removeAll()
                                } label: {
                                    Label("清空全部", systemImage: "trash")
                                }
                            } label: {
                                Image(systemName: "ellipsis.circle")
                            }
                            .accessibilityLabel("更多操作")
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            showInfoSheet = true
                        } label: {
                            Image(systemName: "info.circle")
                        }
                        .accessibilityLabel("使用说明")
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if !store.items.isEmpty {
                        BottomActionBar(
                            store: store,
                            onAdd: { showImportOptions = true },
                            onCrop: { showCropSheet = true },
                            onExport: { showExportSheet = true }
                        )
                    }
                }
            }
            .tint(Color.glassAccent)
        }
        .overlay(alignment: .top) {
            if let toast = store.toast {
                ToastView(message: toast)
                    .padding(.top, 6)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(20)
            }
        }
        .animation(.snappy, value: store.toast?.id)
        .photosPicker(
            isPresented: $showPhotosPicker,
            selection: $photoSelection,
            maxSelectionCount: 60,
            selectionBehavior: .ordered,
            matching: .images,
            preferredItemEncoding: .current
        )
        .onChange(of: photoSelection) { _, newValue in
            guard !newValue.isEmpty else { return }
            store.importPhotos(newValue)
            photoSelection = []
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.image],
            allowsMultipleSelection: true
        ) { result in
            store.importFiles(result)
        }
        .sheet(isPresented: $showCropSheet) {
            CropSheet(store: store)
        }
        .sheet(isPresented: $showExportSheet) {
            ExportSheet(store: store)
        }
        .sheet(isPresented: $showInfoSheet) {
            InfoSheet()
        }
        .sheet(isPresented: $showImportOptions, onDismiss: continuePendingImport) {
            ImportOptionsSheet { kind in
                pendingImport = kind
                showImportOptions = false
            }
        }
        .fullScreenCover(isPresented: $showPreview) {
            if let image = store.previewImage {
                PreviewDetailView(image: image)
            }
        }
    }

    private func continuePendingImport() {
        guard let kind = pendingImport else { return }
        pendingImport = nil
        switch kind {
        case .photos:
            showPhotosPicker = true
        case .files:
            showFileImporter = true
        case .paste:
            store.pasteFromClipboard()
        }
    }
}

@MainActor
private struct BottomActionBar: View {
    @ObservedObject var store: StitchStore
    let onAdd: () -> Void
    let onCrop: () -> Void
    let onExport: () -> Void

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                Button(action: onAdd) {
                    Label("添加", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glass)

                Button(action: onCrop) {
                    Label("裁剪", systemImage: "crop")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glass)

                Button(action: onExport) {
                    Label("导出长图", systemImage: "square.and.arrow.up")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .disabled(store.isAnalyzing || !store.plan.isExportable)
            }
            .controlSize(.large)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }
}
