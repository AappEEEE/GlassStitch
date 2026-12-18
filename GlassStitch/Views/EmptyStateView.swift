import SwiftUI

struct EmptyStateView: View {
    let onPhotos: () -> Void
    let onFiles: () -> Void
    let onPaste: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 16) {
                Image(systemName: "rectangle.stack.badge.plus")
                    .font(.system(size: 36, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .frame(width: 88, height: 88)
                    .glassEffect(.regular.interactive(), in: .circle)
                    .accessibilityHidden(true)

                VStack(spacing: 8) {
                    Text("把截图拼成一张长图")
                        .font(.title2.bold())
                    Text("连续截几张，每张向下滚动约半屏，保留至少 30% 重叠。导入后自动对齐，全程本机处理。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 26)
            .frame(maxWidth: .infinity)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 32, style: .continuous))

            GlassEffectContainer(spacing: 12) {
                VStack(spacing: 12) {
                    ImportActionButton(
                        title: "从相册选择",
                        systemImage: "photo.on.rectangle.angled",
                        prominent: true,
                        action: onPhotos
                    )
                    HStack(spacing: 12) {
                        ImportActionButton(
                            title: "从文件导入",
                            systemImage: "folder",
                            prominent: false,
                            action: onFiles
                        )
                        ImportActionButton(
                            title: "粘贴截图",
                            systemImage: "doc.on.clipboard",
                            prominent: false,
                            action: onPaste
                        )
                    }
                }
            }

            VStack(alignment: .leading, spacing: 14) {
                StepRow(
                    icon: "1.circle.fill",
                    title: "先截图，再滚动半屏",
                    detail: "相邻两张要有重复内容，重叠越多越稳。"
                )
                StepRow(
                    icon: "2.circle.fill",
                    title: "复制并删除也能用",
                    detail: "截图后选“复制并删除”，回到这里点粘贴即可。"
                )
                StepRow(
                    icon: "3.circle.fill",
                    title: "检查后导出",
                    detail: "每处衔接都会自动校验；有歧义时停止导出并提示。"
                )
            }
            .glassCard(cornerRadius: 30, padding: 20)
        }
    }
}

private struct StepRow: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Color.glassAccent)
                .symbolRenderingMode(.hierarchical)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
