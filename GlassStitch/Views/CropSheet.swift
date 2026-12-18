import SwiftUI

struct CropSheet: View {
    @ObservedObject var store: StitchStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: CropInsets = .zero
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            ScrollView {
                GlassEffectContainer(spacing: 18) {
                    VStack(spacing: 18) {
                        previewCard
                        controlsCard
                    }
                }
                .padding(16)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("固定栏裁剪")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("应用") {
                        store.applyCrop(draft)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .onAppear {
            if !loaded {
                draft = store.crop
                loaded = true
            }
        }
    }

    @ViewBuilder
    private var previewCard: some View {
        if let first = store.items.first {
            let previewHeight: CGFloat = 390
            let aspect = CGFloat(first.pixelWidth) / CGFloat(max(first.pixelHeight, 1))
            let previewWidth = previewHeight * aspect
            let topHeight = previewHeight * CGFloat(draft.top) / CGFloat(max(first.pixelHeight, 1))
            let bottomHeight = previewHeight * CGFloat(draft.bottom) / CGFloat(max(first.pixelHeight, 1))

            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text("裁剪预览")
                        .font(.headline)
                    Spacer()
                    Text("第 1 张 · 调整后点应用")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                ZStack(alignment: .top) {
                    Image(uiImage: first.thumbnail)
                        .resizable()
                        .scaledToFill()
                        .frame(width: previewWidth, height: previewHeight)
                        .clipped()
                    VStack(spacing: 0) {
                        if topHeight > 0 {
                            ZStack(alignment: .bottomLeading) {
                                Rectangle()
                                    .fill(Color.black.opacity(0.58))
                                if topHeight > 24 {
                                    Text("顶部固定栏")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.white)
                                        .padding(6)
                                }
                            }
                            .frame(width: previewWidth, height: topHeight)
                            .clipped()
                        }
                        Spacer(minLength: 0)
                        if bottomHeight > 0 {
                            ZStack(alignment: .topLeading) {
                                Rectangle()
                                    .fill(Color.black.opacity(0.58))
                                if bottomHeight > 24 {
                                    Text("底部固定栏")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.white)
                                        .padding(6)
                                }
                            }
                            .frame(width: previewWidth, height: bottomHeight)
                            .clipped()
                        }
                    }
                    .frame(width: previewWidth, height: previewHeight)
                    .allowsHitTesting(false)
                }
                .frame(width: previewWidth, height: previewHeight)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .frame(maxWidth: .infinity)
            }
            .glassCard(cornerRadius: 30, padding: 16)
        }
    }

    private var controlsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Label("顶部裁剪", systemImage: "arrow.up.to.line")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(draft.top) px")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(
                value: Binding(
                    get: { Double(draft.top) },
                    set: { setTop(Int($0.rounded())) }
                ),
                in: 0...Double(sideMax),
                step: 1
            )
            .tint(Color.glassAccent)
            .accessibilityLabel("顶部裁剪")
            .accessibilityValue("\(draft.top) 像素")

            Divider()
                .opacity(0.5)

            HStack(alignment: .firstTextBaseline) {
                Label("底部裁剪", systemImage: "arrow.down.to.line")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(draft.bottom) px")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(
                value: Binding(
                    get: { Double(draft.bottom) },
                    set: { setBottom(Int($0.rounded())) }
                ),
                in: 0...Double(sideMax),
                step: 1
            )
            .tint(Color.glassAccent)
            .accessibilityLabel("底部裁剪")
            .accessibilityValue("\(draft.bottom) 像素")

            Button {
                draft = store.suggestedCrop.clamped(forHeight: fullHeight)
            } label: {
                Label("重新智能识别固定栏", systemImage: "wand.and.stars")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glass)
            .controlSize(.large)

            Text("只裁掉所有截图里位置不变的顶部/底部区域，例如状态栏、导航栏、标签栏和输入框。它们若不裁掉，会在长图里重复出现。悬浮按钮或随内容滚动的栏位请回到截图时避开。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .glassCard(cornerRadius: 30, padding: 18)
    }

    private var fullHeight: Int {
        store.items.first?.pixelHeight ?? 0
    }

    private var sideMax: Int {
        max(1, Int(Double(fullHeight) * 0.35))
    }

    private var maxTotal: Int {
        max(1, Int(Double(fullHeight) * 0.60))
    }

    private func setTop(_ value: Int) {
        let top = max(0, min(value, sideMax))
        var bottom = draft.bottom
        if top + bottom > maxTotal {
            bottom = max(0, maxTotal - top)
        }
        draft = CropInsets(top: top, bottom: bottom)
    }

    private func setBottom(_ value: Int) {
        let bottom = max(0, min(value, sideMax))
        var top = draft.top
        if top + bottom > maxTotal {
            top = max(0, maxTotal - bottom)
        }
        draft = CropInsets(top: top, bottom: bottom)
    }
}
