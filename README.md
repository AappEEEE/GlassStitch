# GlassStitch

<img src="GlassStitch/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png" width="144" alt="GlassStitch 图标">

**只做多图拼接的 iOS 26 长截图工具。** 不录屏、不联网、不上传截图；使用标准 SwiftUI 与 Liquid Glass 控件，自带多尺度对齐校验，宁可阻止导出也不悄悄拼错。

[![Build & Release](https://github.com/AappEEEE/GlassStitch/actions/workflows/build.yml/badge.svg)](https://github.com/AappEEEE/GlassStitch/actions/workflows/build.yml)
[![Latest Release](https://img.shields.io/github/v/release/AappEEEE/GlassStitch?include_prereleases&label=release)](https://github.com/AappEEEE/GlassStitch/releases/latest)

## 特性

- **三种导入方式**：系统相册多选（按选择顺序）、文件多选、剪贴板图片粘贴。截图后选择“复制并删除”的流程可以直接使用：复制后切到 GlassStitch，点“粘贴截图”即可。
- **多图拼接，不录屏**：将同一页面连续滚动的截图按重叠内容严格对齐，输出一张完整长图。单张图片可直接裁剪导出。
- **不靠生成式 AI 猜位置**：
  - 检查所有图片的分辨率是否一致，有无损坏或解码失败。
  - 裁剪后的内容区域在多个分辨率上搜索重叠位置，并用局部残差与“最佳候选领先第二名多少”共同判定置信度。
  - 画面几乎相同的重复截图自动跳过，不重复占用高度。
  - 顺序颠倒时提示调整；有多个同样合理的位置、滚动过远、重叠不足或内容发生变化时**阻止导出**并说明原因，不输出可能错位的结果。
- **固定栏裁剪**：自动估计顶部/底部固定栏（状态栏、导航栏、底部指示条等）的裁剪建议，也可以手动微调；只拼接滚动内容。
- **顺序管理**：胶片式缩略图条，支持拖拽重排和菜单前移/后移/删除；每张图的状态、每对相邻图的诊断信息都直接可见。
- **标准 Liquid Glass 界面**：背景使用 `MeshGradient` 提供可折射的色彩，前景统一使用系统 `.glassEffect`、`.glass`、`.glassProminent`、`GlassEffectContainer`、原生工具栏和分段控件，不绘制仿玻璃材质。
- **预览与导出**：点按预览卡进入全屏，可双指缩放和双击放大检查接缝。支持 PNG（无损）、HEIC（高质量小体积）、JPEG（高兼容），可保存到相册或经系统分享面板存储到“文件”和发送给其他 App。
- **全程本机处理**：没有服务器、统计 SDK 或第三方依赖。

## 系统要求与安装

| 项目 | 要求 |
| --- | --- |
| 系统版本 | iOS / iPadOS 26.0 或更高（仅 iPhone 竖屏布局） |
| 构建环境 | Xcode 26.x、iOS 26 SDK、XcodeGen |
| 分发格式 | 未签名 `GlassStitch-unsigned.ipa` |
| 安装方式 | SideStore（使用自己的账号重签名）或 LiveContainer 导入 |
| JIT | **不需要**，全部为纯 Swift/SwiftUI 代码 |

> 未签名 IPA 不能直接装到普通非越狱设备；需要由 SideStore 重签名，或导入 LiveContainer。Bundle ID 为 `app.glassstitch.ios`，最低系统版本为 `26.0`。本项目与 SideStore、LiveContainer、Apple 均无关联。

### 从 Releases 安装

1. 打开 [Releases](https://github.com/AappEEEE/GlassStitch/releases/latest)，下载 `GlassStitch-unsigned.ipa` 和 `GlassStitch-unsigned.ipa.sha256`。
2. 校验文件（可选但推荐）：
   ```bash
   # macOS / Linux
   shasum -a 256 -c GlassStitch-unsigned.ipa.sha256
   # Windows PowerShell
   Get-FileHash .\GlassStitch-unsigned.ipa -Algorithm SHA256
   ```
   `sha256` 文件中的文件名是 `GlassStitch-unsigned.ipa`，请先把两个文件放到同一目录，并在该目录运行校验命令。
3. **SideStore**：在 SideStore 中通过“+”导入下载的 IPA，选择自己的证书/账号配置后安装。若此前装过同一 Bundle ID 的其他签名版本，请先确认是否保留数据。
4. **LiveContainer**：在 LiveContainer 的 Apps 页通过“+”导入 IPA，然后在其中启动。本应用不需要开启 JIT。

应用启动后：

1. 连续截图时每张向下滚动约半屏，相邻两张保留 **至少 30%** 的重叠内容；相邻两张之间不要插入无关画面。
2. 点右下角 **添加**，选择相册、文件或粘贴剪贴板图片。
3. 查看顶部状态卡与接缝诊断；若有红色阻断项，按提示调整顺序、减少滚动距离或重新截图。
4. 如果状态栏、导航栏、输入框或底部指示条在截图中重复出现，点 **裁剪** 去掉这些固定栏。
5. 状态显示“可导出”后点 **导出长图**，选择格式，然后保存到相册或分享到“文件”。

## 准确度说明与边界

GlassStitch 的目标不是“任何图片都强行拼起来”，而是**只在能够可靠确定唯一重叠位置时拼接**：

- 相邻帧需要属于同一页面内容、像素宽度/高度一致，并且实际滚动距离小于内容高度的 80%（至少保留 20% 重叠作为搜索下限）。为获得足够置信度，建议实际保留 30% 以上重叠。
- 固定不动的元素（状态栏、固定导航栏、悬浮按钮、输入框、进度条等）会在每一帧重复出现，应通过裁剪去除；如果悬浮按钮位于内容区域内部，裁剪无法单独去除它，建议截图时避开或改用其他工具。
- 视频、轮播图、广告、时间戳、正在加载的骨架屏等相邻帧间会变化的内容会降低可匹配区域；若它们占比较大，可能被判定为无法对齐。这是有意的保护。
- 截取时滚动过远导致重叠太少、重复的周期性内容（例如大量相同卡片）导致的多种可能位置，都会被阻止并提示，而不是输出错位长图。
- 输出宽度上限默认约 2800 万像素（高度同比例缩放），这是为了控制 iPhone 上的内存占用；超长网页会自动等比缩小输出，原截图不受影响。导出面板会显示实际像素尺寸与是否发生缩放。
- 输入图片最多一次选择 60 张相册图片；文件导入和多次追加不受此单次选择限制，但极多图片的合成时间与内存开销会上升。

## 从源码构建与测试

需要 macOS + Xcode 26.x（含 iOS 26 SDK）。

```bash
brew install xcodegen
xcodegen generate
open GlassStitch.xcodeproj
```

选择 `GlassStitch` scheme 和任意 iOS 26 模拟器或真机运行。命令行等价操作：

```bash
# 模拟器单元测试
xcodebuild test \
  -project GlassStitch.xcodeproj \
  -scheme GlassStitch \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=latest'

# 生成未签名的 iphoneos Release 构建
xcodebuild build \
  -project GlassStitch.xcodeproj \
  -scheme GlassStitch \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""
```

仓库不提交 `.xcodeproj` 与构建产物；`project.yml` 是工程配置的唯一来源。

## GitHub Actions 与 Releases

工作流位于 [`.github/workflows/build.yml`](.github/workflows/build.yml)：

- **push 到 `main` / Pull Request / 手动触发**：在 GitHub 托管的 `macos-26` 运行器上生成工程 → 在 iOS 模拟器执行全部单元测试 → 以 `iphoneos` Release 且禁用签名的方式构建 → 打包为 `Payload/GlassStitch.app` 结构的未签名 IPA → 计算 SHA-256 → 上传 Artifact（保留 14 天）。
- **推送 `v*` 标签**：完成上述构建后，由单独的 `release` 作业将 IPA 与 SHA-256 文件发布/更新到 GitHub Releases。
- 发布作业只有 `contents: write` 权限；构建作业仅可读取代码，令牌不写入产物。依赖使用固定版本的官方 Action（`actions/checkout@v7.0.1`、`actions/upload-artifact@v7.0.2`、`actions/download-artifact@v8.0.2`）。打包只在 macOS 构建运行器上执行，发布运行器只做下载与上传。

发布新版本：

```bash
git tag v1.0.0
git push origin v1.0.0
```

标签会触发 Release；如果构建失败则不会发布。也可以在 Actions 页面手动运行 `workflow_dispatch`，只生成可下载的 Artifact，不创建 Release。

## 算法实现概览

核心在 [`GlassStitch/Services/StitchEngine.swift`](GlassStitch/Services/StitchEngine.swift)：

1. **解码归一化**：ImageIO 根据 EXIF Orientation 变换像素，确保竖拍/旋转过的截图按视觉方向处理；缩略图只在解码阶段降采样以节省内存。
2. **灰度与边缘结构**：裁剪固定栏后转灰度；计算轻度平滑后的 Sobel 梯度幅值图。比较结构图而不是原始 RGB，可降低亮度/色彩细微变化的影响，同时保留文字、图标和边界的结构。
3. **粗到精搜索**：粗尺度宽 64 px 做全范围扫描，取互不靠近的局部极小值；中尺度宽 240 px 在每个候选附近精修；最后回到原分辨率精修并比较真正不同的谷底。
4. **抗局部干扰的代价**：将重叠区分成若干水平条带，计算对应像素结构值的平均绝对差；排序后只平均表现最好的 80% 条带，避免固定浮层或小块动态内容完全掩盖真实匹配，同时仍要求整体残差足够低。
5. **唯一性与置信度**：最佳残差必须 ≤ 18；最佳谷底与第二候选的成本差（margin）必须 ≥ 0.75。差距越大置信度越高；若只有唯一候选则视为高 margin。
6. **结果分类**：位移 ≤ 2 px 且残差 ≤ 3 视为重复并跳过；交换两张仍能对齐则判为顺序颠倒；残差低但 margin 不足、存在同样合理的多个位置时判为歧义并阻止导出；其余无重叠或分辨率不一致同样阻止整张长图导出。
7. **精确落像素**：首帧绘制裁剪后的内容区；之后每个对齐帧只绘制**底部 `shift` 行**，直接接到画布底部，重叠区不重绘、不缩放位移。最终尺寸为裁剪后首帧高度加所有有效 `shift`，坐标取整保持行连续。
8. **导出**：使用 Display P3 位图上下文合成；PNG 无损，HEIC/JPEG 使用 ImageIO 高质量编码；超大长图按统一比例缩小到像素预算内。导出文件写入应用缓存目录后通过系统分享/相册接口交付。

固定栏建议在 [`CropAdvisor.swift`](GlassStitch/Services/CropAdvisor.swift)：根据相邻截图行亮度剖面判断顶部/底部稳定区域，仅作为可修改的建议，不会强制裁剪。

## 测试

[`Tests/GlassStitchTests`](Tests/GlassStitchTests) 中的 XCTest 覆盖：

- 对 390 × 520 的合成连续帧（文档总高 1010 px）精确恢复 `shift = [170, 180, 140]`，并逐像素比对整张输出，验证接缝不错位、无缺行。
- 重复帧跳过且不增加高度、不破坏后续对齐。
- 逆序帧被识别并阻止导出；无重叠、低唯一性 margin（歧义）、分辨率不一致、损坏图片均阻止整张导出。
- 带固定顶部/底部栏的截图：裁剪后只拼接滚动内容，输出与原文档逐像素一致。
- 裁剪参数钳制、空输入、过大裁剪、像素预算缩放。
- PNG/HEIC/JPEG 编码与解码、缩略图与导入元数据、非法数据拒绝。

## 项目结构

```text
GlassStitch/
  App/GlassStitchApp.swift          App 入口
  Models/StitchModels.swift         导入、裁剪、对齐计划、导出格式等模型
  Services/
    ImageDecoder.swift              ImageIO 解码、方向归一化、导入构造
    StitchEngine.swift              多尺度对齐、阻断策略与精确像素合成
    CropAdvisor.swift               固定栏裁剪建议
    PhotoSaver.swift                ImageIO 编码与相册写入
  Stores/StitchStore.swift          导入/重排/分析/导出状态机
  Views/                            Liquid Glass 界面与全屏缩放预览
  Resources/Info.plist              权限与基础配置
  Resources/Assets.xcassets/        AppIcon
Tests/GlassStitchTests/             单元测试
scripts/make_icon.py                可复现的图标生成脚本
project.yml                          XcodeGen 工程定义
.github/workflows/build.yml         CI 构建、测试、打包、发布
```

## 隐私

所有图片仅在设备本地解码、匹配和合成。详见 [PRIVACY.md](PRIVACY.md)。

## 许可

[MIT](LICENSE)
