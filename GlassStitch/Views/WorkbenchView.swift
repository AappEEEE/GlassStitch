import SwiftUI
import UIKit

struct WorkbenchView: View {
    @ObservedObject var store: StitchStore
    let onPreview: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            SummaryGlassCard(store: store)
            FilmstripView(store: store)

            if let preview = store.previewImage {
                PreviewGlassCard(image: preview, isAnalyzing: store.isAnalyzing, onOpen: onPreview)
            } else if let fatal = store.plan.fatalMessage {
                MessageGlassCard(
                    icon: "exclamationmark.triangle.fill",
                    tint: .orange,
                    title: "无法生成预览",
                    text: fatal
                )
            } else if store.isAnalyzing {
                MessageGlassCard(
                    icon: "sparkles",
                    tint: .glassAccent,
                    title: "正在寻找唯一对齐位置",
                    text: "先粗对齐，再逐像素精修，并检查每个候选位置是否足够独特。"
                )
            }

            if !store.plan.blockingPairs.isEmpty {
                DiagnosticsCard(store: store)
            }
        }
    }
}

private struct SummaryGlassCard: View {
    @ObservedObject var store: StitchStore

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: statusSymbol)
                .font(.title2.weight(.semibold))
                .foregroundStyle(statusColor)
                .symbolRenderingMode(.hierarchical)
                .frame(width: 52, height: 52)
                .glassEffect(.regular, in: .circle)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(statusTitle)
                    .font(.headline)
                Text(statusDetail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if store.isAnalyzing {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("正在分析")
            }
        }
        .glassCard(cornerRadius: 28, padding: 16)
    }

    private var statusSymbol: String {
        if store.isAnalyzing { return "sparkles" }
        if store.plan.fatalMessage != nil { return "exclamationmark.triangle.fill" }
        if !store.plan.isExportable { return "exclamationmark.triangle.fill" }
        return store.items.count == 1 ? "checkmark.circle.fill" : "checkmark.seal.fill"
    }

    private var statusColor: Color {
        if store.isAnalyzing { return .glassAccent }
        if store.plan.fatalMessage != nil { return .orange }
        if !store.plan.isExportable { return .red }
        return .green
    }

    private var statusTitle: String {
        if store.isAnalyzing { return "正在分析截图…" }
        if store.plan.fatalMessage != nil { return "需要调整后才能继续" }
        if store.plan.isExportable {
            return store.items.count == 1 ? "单张截图已就绪" : "拼接完成，可以导出"
        }
        return "还不能导出"
    }

    private var statusDetail: String {
        if store.isAnalyzing {
            return "正在寻找唯一的重叠位置并生成预览。"
        }
        if let fatal = store.plan.fatalMessage {
            return fatal
        }
        if store.plan.isExportable {
            if store.items.count == 1 {
                return "\(store.plan.width) × \(store.plan.totalHeight) px · 导出时会裁掉所选固定栏"
            }
            var parts = [
                "\(store.plan.usedIndices.count) 张有效截图",
                "成图 \(store.plan.width) × \(store.plan.totalHeight) px"
            ]
            if !store.plan.duplicates.isEmpty {
                parts.append("已跳过 \(store.plan.duplicates.count) 张重复")
            }
            return parts.joined(separator: " · ")
        }
        return "\(store.plan.blockingPairs.count) 处衔接没有通过校验，请查看下方原因并调整顺序或裁剪。"
    }
}

private struct PreviewGlassCard: View {
    let image: UIImage
    let isAnalyzing: Bool
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            GeometryReader { proxy in
                let width = proxy.size.width
                let naturalHeight = width * image.size.height / max(image.size.width, 1)
                ZStack(alignment: .top) {
                    Color.clear
                    Image(uiImage: image)
                        .resizable()
                        .frame(width: width, height: naturalHeight, alignment: .top)

                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        LinearGradient(
                            colors: [Color.black.opacity(0), Color.black.opacity(0.42)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: 96)
                    }
                    .frame(width: width, height: proxy.size.height)
                    .allowsHitTesting(false)

                    Label("点按放大检查接缝", systemImage: "magnifyingglass")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .glassEffect(.regular, in: .capsule)
                        .padding(.bottom, 14)
                        .frame(width: width, height: proxy.size.height, alignment: .bottom)
                        .allowsHitTesting(false)

                    if isAnalyzing {
                        ProgressView()
                            .padding(12)
                            .glassEffect(.regular, in: .circle)
                            .padding(14)
                            .frame(width: width, height: proxy.size.height, alignment: .topTrailing)
                            .accessibilityLabel("正在更新预览")
                    }
                }
                .frame(width: width, height: proxy.size.height, alignment: .top)
                .clipped()
            }
            .frame(height: 480)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("查看完整长图，可缩放检查接缝")
        .padding(8)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
    }
}

private struct MessageGlassCard: View {
    let icon: String
    let tint: Color
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3.weight(.semibold))
                .foregroundStyle(tint)
                .symbolRenderingMode(.hierarchical)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(text)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .glassCard(cornerRadius: 28, padding: 18)
    }
}

private enum FilmstripItemStatus {
    case ok
    case duplicate
    case blocked
}

private struct FilmstripView: View {
    @ObservedObject var store: StitchStore

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("截图顺序")
                    .font(.headline)
                Spacer()
                Text("长按拖动 · ⋯ 调整")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(Array(store.items.enumerated()), id: \.element.id) { entry in
                        let index = entry.offset
                        let item = entry.element
                        FilmstripCell(
                            index: index,
                            item: item,
                            status: status(for: index),
                            canMoveBack: index > 0,
                            canMoveForward: index < store.items.count - 1,
                            onMoveBack: { store.moveImage(id: item.id, by: -1) },
                            onMoveForward: { store.moveImage(id: item.id, by: 1) },
                            onDelete: { store.removeImage(id: item.id) }
                        )
                        .draggable(item.id.uuidString)
                        .dropDestination(for: String.self) { values, _ in
                            guard let raw = values.first,
                                  let dragged = UUID(uuidString: raw),
                                  dragged != item.id else {
                                return false
                            }
                            store.moveImage(id: dragged, before: item.id)
                            return true
                        }
                    }
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 2)
            }
            .scrollIndicators(.hidden)
        }
        .glassCard(cornerRadius: 30, padding: 16)
    }

    private func status(for index: Int) -> FilmstripItemStatus {
        if store.plan.duplicates.contains(index) { return .duplicate }
        if store.plan.blockingPairs.contains(where: { $0.currentIndex == index }) { return .blocked }
        return .ok
    }
}

private struct FilmstripCell: View {
    let index: Int
    let item: ImportedImage
    let status: FilmstripItemStatus
    let canMoveBack: Bool
    let canMoveForward: Bool
    let onMoveBack: () -> Void
    let onMoveForward: () -> Void
    let onDelete: () -> Void

    var body: some View {
        ZStack {
            Image(uiImage: item.thumbnail)
                .resizable()
                .scaledToFill()
                .frame(width: 84, height: 148)
                .clipped()
            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.28)],
                startPoint: .center,
                endPoint: .bottom
            )
        }
        .frame(width: 84, height: 148)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(alignment: .topLeading) {
            Text("\(index + 1)")
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .frame(width: 28, height: 28)
                .glassEffect(.regular, in: .circle)
                .padding(6)
                .accessibilityLabel("第 \(index + 1) 张")
        }
        .overlay(alignment: .bottomLeading) {
            Image(systemName: statusSymbol)
                .font(.caption.weight(.bold))
                .foregroundStyle(statusColor)
                .frame(width: 28, height: 28)
                .glassEffect(.regular, in: .circle)
                .padding(6)
                .accessibilityLabel(statusLabel)
        }
        .overlay(alignment: .bottomTrailing) {
            Menu {
                Button {
                    onMoveBack()
                } label: {
                    Label("前移一位", systemImage: "arrow.left")
                }
                .disabled(!canMoveBack)

                Button {
                    onMoveForward()
                } label: {
                    Label("后移一位", systemImage: "arrow.right")
                }
                .disabled(!canMoveForward)

                Divider()

                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Label("删除这张", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.caption.weight(.bold))
                    .frame(width: 28, height: 28)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
            .padding(6)
            .accessibilityLabel("第 \(index + 1) 张截图的操作")
        }
    }

    private var statusSymbol: String {
        switch status {
        case .ok: return "checkmark"
        case .duplicate: return "minus"
        case .blocked: return "exclamationmark"
        }
    }

    private var statusColor: Color {
        switch status {
        case .ok: return .green
        case .duplicate: return .secondary
        case .blocked: return .orange
        }
    }

    private var statusLabel: String {
        switch status {
        case .ok: return "已对齐"
        case .duplicate: return "重复，已跳过"
        case .blocked: return "衔接未通过校验"
        }
    }
}

private struct DiagnosticsCard: View {
    @ObservedObject var store: StitchStore

    var body: some View {
        let pairs = store.plan.blockingPairs
        VStack(alignment: .leading, spacing: 12) {
            Label("需要处理的衔接", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(.orange)
            ForEach(Array(pairs.enumerated()), id: \.element.id) { entry in
                VStack(alignment: .leading, spacing: 4) {
                    Text("第 \(entry.element.baseIndex + 1) 张 → 第 \(entry.element.currentIndex + 1) 张")
                        .font(.subheadline.weight(.semibold))
                    Text(entry.element.message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if entry.offset < pairs.count - 1 {
                    Divider()
                        .opacity(0.5)
                }
            }
            Text("建议把相邻两张截得更接近，确保后一张的顶部与上一张底部约一半内容相同；若底部有固定栏，请先裁剪。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .glassCard(cornerRadius: 28, padding: 18)
    }
}
