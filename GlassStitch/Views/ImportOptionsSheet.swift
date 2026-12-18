import SwiftUI

struct ImportOptionsSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onSelect: (ImportKind) -> Void

    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 6) {
                Text("添加截图")
                    .font(.title3.bold())
                Text("可一次选择多张，导入后按顺序拼接，也可以再拖动调整。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            GlassEffectContainer(spacing: 12) {
                VStack(spacing: 12) {
                    ImportActionButton(
                        title: "从相册选择",
                        systemImage: "photo.on.rectangle.angled",
                        prominent: true,
                        action: { onSelect(.photos) }
                    )
                    ImportActionButton(
                        title: "从文件导入",
                        systemImage: "folder",
                        prominent: false,
                        action: { onSelect(.files) }
                    )
                    ImportActionButton(
                        title: "粘贴剪贴板图片",
                        systemImage: "doc.on.clipboard",
                        prominent: false,
                        action: { onSelect(.paste) }
                    )
                }
            }

            Button {
                dismiss()
            } label: {
                Text("取消")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glass)
            .controlSize(.large)
        }
        .padding(.horizontal, 20)
        .padding(.top, 26)
        .padding(.bottom, 12)
        .presentationDetents([.height(400)])
        .presentationDragIndicator(.visible)
    }
}
