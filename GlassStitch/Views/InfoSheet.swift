import SwiftUI

struct InfoSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                GlassEffectContainer(spacing: 18) {
                    VStack(spacing: 18) {
                        InfoCard(
                            icon: "rectangle.stack",
                            title: "只做多图拼接",
                            text: "GlassStitch 不录屏、不联网。连续截图时每张向下滚动约半屏，让相邻两张保留至少 30% 的重叠内容。相邻两张之间不要插入其他画面。"
                        )
                        InfoCard(
                            icon: "checkmark.shield",
                            title: "为什么要校验",
                            text: "拼接前会在多个分辨率下寻找唯一的重叠位置：\n• 几乎相同的截图会自动跳过\n• 顺序颠倒会提示调整\n• 出现多个同样合理的候选位置，或滚动过远，会阻止导出\n• 分辨率不一致或图片损坏也会阻止导出\n\n状态栏、导航栏、底栏和输入框建议在“裁剪”里裁掉，否则会在长图里重复出现。悬浮按钮或随内容滚动的内容需要截图时避开。"
                        )
                        InfoCard(
                            icon: "lock",
                            title: "隐私与权限",
                            text: "所有图片都在本机处理。相册写入权限只用于把导出的长图保存回相册；应用没有服务器，也不会上传截图。"
                        )
                        InfoCard(
                            icon: "wand.and.stars",
                            title: "系统与安装",
                            text: "要求 iOS 26 或更高版本，界面使用系统标准的 Liquid Glass。未签名 IPA 可由 SideStore 重签名或由 LiveContainer 导入安装，不需要启用 JIT。"
                        )
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Label("关于", systemImage: "info.circle")
                                    .font(.headline)
                                Spacer()
                                Text(appVersion)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            Link(destination: URL(string: "https://github.com/AappEEEE/GlassStitch")!) {
                                Label("在 GitHub 查看源码", systemImage: "chevron.left.forwardslash.chevron.right")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.glass)
                            .controlSize(.large)
                        }
                        .glassCard(cornerRadius: 30, padding: 18)
                    }
                }
                .padding(16)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("使用说明")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private var appVersion: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "v\(version) (\(build))"
    }
}

private struct InfoCard: View {
    let icon: String
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: icon)
                .font(.headline)
                .symbolRenderingMode(.hierarchical)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .glassCard(cornerRadius: 30, padding: 18)
    }
}
