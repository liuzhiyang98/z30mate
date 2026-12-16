# Z30Mate · 尼康 Z30 iPhone 助手

一个装在 iPhone 里的 Z30 随身工具：**查参数、算景深、看 EXIF、学基础**，V1.1 新增**照片编辑 + 参数水印 + 一键出片**。

## 功能

| 模块 | 能力 |
|---|---|
| 速查 | 6 个场景（人像/风光/夜景/运动/Vlog/室内）参数建议 + Z30 规格 |
| 辅助 | 景深 / 超焦距 / 曝光估算，按 Z30 的 DX 画幅（裁切 1.5、CoC 0.02mm） |
| 相册 | EXIF 只读查看（JPEG/HEIC/NEF），裁剪/旋转/参数水印/一键出片，导出全尺寸副本 |
| 学习 | 12 张离线短卡片：曝光、对焦、构图、视频基础 |

**一键出片** = Core Image 系统自动增强（明暗/色彩）+ 参数水印 + 导出，本地几十毫秒、离线、零成本。这不是 AI 磨皮瘦脸换背景——那是云端大模型 + 按张收费的商业软件，本项目不实现也不宣称。

## 构建

本仓库配置了 GitHub Actions（`.github/workflows/build-ios.yml`）：push 到 `main` 即在 macOS runner 上编译**未签名 IPA**，全程不需要任何 Apple 凭据。也可在 Actions 页手动点 `Run workflow`。

- 工程：`Z30MateApp.xcodeproj`，scheme/target 均为 `Z30Mate`，iOS 17+
- 源码：`Z30Mate/`（83 个 Swift 文件 + 3 个内置 JSON）
- 唯一 SPM 依赖：EXIFKit `exact 0.1.0`（MIT）
- 重新生成工程：`python3 scripts/generate_xcodeproj.py`，自检：`--check`

## 在 iPhone 上运行（不花钱）

编译出的 IPA 是**未签名**的，iOS 不允许直接安装。用你自己的**免费 Apple ID** 侧载签名：

1. 在本仓库 Actions 页下载编译产物的 artifact，解压得到 `.ipa`
2. Windows 安装 [Sideloadly](https://sideloadly.io/)（或 AltStore）
3. 数据线连接 iPhone → 拖入 IPA → 填 Apple ID → Start
4. iPhone：设置 → 隐私与安全性 → 开发者模式（打开，重启）；设置 → 通用 → VPN与设备管理 → 信任证书

**免费账号限制**：签名 7 天过期需重签（数据不丢）、同时最多 3 个侧载 App、不能上架或分发给别人。建议专门注册一个小号用于签名。

## 许可与商标

- EXIFKit (MIT) 许可全文见 `Z30Mate/THIRD_PARTY_LICENSES.txt`
- 仅引用尼康公开规格事实；Z30Mate 非尼康官方应用，不使用 NIKON 商标做图标
- 只引入 MIT / BSD / Apache-2.0 / CC BY 4.0 许可的组件
