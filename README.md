# Edge Pasteboard

一个原生、轻量的 macOS 剪贴板历史托盘。默认使用 `⇧⌘V` 从屏幕底部唤出，也可以停靠到顶部、左侧或右侧。

## 设计原则

- Swift + AppKit 主界面，菜单栏运行，不显示 Dock 图标。
- macOS 26 运行时自动采用 `NSGlassEffectView`；较早系统使用 `NSVisualEffectView`。
- 只有托盘外壳使用玻璃材质，历史卡片使用普通系统材质。
- 本地保存，默认保留 30 天并显示最新 200 条；置顶内容不受时间和条数自动清理。
- 只轮询 `NSPasteboard.changeCount`，剪贴板变化后才读取数据。
- 历史文件带版本号、上一版备份和损坏隔离恢复；不会因单个 JSON 损坏直接覆盖原文件。
- 图片按内容哈希去重，单张最大 32 MiB / 8000 万像素，总图片历史最多 512 MiB。

## 构建

```bash
./build_app.sh
open dist/EdgePasteboard.app
```

当前代码可以仅依靠 Apple Command Line Tools 构建。使用 Xcode 26 构建时，应用会在 macOS 26 上直接启用原生 Liquid Glass。

完整的 macOS 26 构建、测试、性能与界面证据见
[`qa/macos26-final/QA-RESULTS.md`](qa/macos26-final/QA-RESULTS.md)。

## DMG 与正式发布

原生 Xcode 工程就绪后，可生成不会写入 `/Applications` 的本机测试 DMG：

```bash
Scripts/build_dmg.sh
```

脚本会执行 Xcode Release 构建、检查版本和 Info.plist、签名应用、创建
Applications 快捷方式、挂载并临时复制自检。没有 Developer ID 证书时使用
ad-hoc 签名，并明确标记为不可公开分发；不会伪造 Gatekeeper 或公证成功。

配置 Keychain 中的 notarytool profile 后，才会执行正式公证与 stapler：

```bash
NOTARYTOOL_PROFILE=EdgePasteboard-Notary Scripts/build_dmg.sh
```

签名证书、Team ID、Bundle ID、官网 DMG 与 TestFlight 的独立流程见
[`SIGNING.md`](SIGNING.md)。图标继续保留 `.icns` 回退，同时提供 Xcode
AppIcon asset catalog 和 Icon Composer 的 Default、Dark、Mono 三层素材。

### Gitee 公开测试包

在暂不购买开发者账号的阶段，可以运行：

```bash
Scripts/build_dmg.sh
```

`dist` 中会生成 DMG、App 和对应的 `.sha256` 校验文件，可上传到 Gitee
Release。没有证书时构建脚本会明确使用 ad-hoc 签名，这适合知情测试，不等于
Apple 信任的正式发行包：测试用户可能需要右键选择“打开”，或前往“系统设置 →
隐私与安全性”选择“仍要打开”。每次重新构建的 ad-hoc 身份都会变化，系统可能要求
重新允许剪贴板和自动粘贴权限。

下载后可校验：

```bash
shasum -a 256 -c EdgePasteboard-0.1.0-macOS.dmg.sha256
```

## 操作

- `⇧⌘V`：显示或隐藏托盘
- `←` / `→`：切换卡片
- `Return`：恢复内容并在已允许事件发布时自动粘贴
- `⌥Return`：纯文本粘贴
- `⌘1`…`⌘9`：快速选择
- `⌘P`：置顶或取消置顶
- `Delete`：删除当前记录
- `Esc`：收起托盘

菜单栏中的“历史记录”可设置：

- 保留时间：1 天、7 天、30 天或永久
- 显示条数：最新 50、100、200 或 500 条，置顶内容除外

历史策略每小时自动检查一次；删除、清空、过期和条数淘汰后，对应图片文件也会清理。

## 演示模式

使用内置示例数据启动，便于检查界面：

```bash
EDGE_PASTEBOARD_DEMO=1 dist/EdgePasteboard.app/Contents/MacOS/EdgePasteboard
```
