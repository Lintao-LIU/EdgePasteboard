# Edge Pasteboard

一个原生、轻量的 macOS 剪贴板历史托盘。默认使用 `⇧⌘V` 从屏幕底部唤出，也可以停靠到顶部、左侧或右侧。

## 设计原则

- Swift + AppKit 主界面，菜单栏运行，不显示 Dock 图标。
- macOS 26 运行时自动采用 `NSGlassEffectView`；较早系统使用 `NSVisualEffectView`。
- 只有托盘外壳使用玻璃材质，历史卡片使用普通系统材质。
- 本地保存，默认最多 200 条；不包含网络请求或遥测。
- 只轮询 `NSPasteboard.changeCount`，剪贴板变化后才读取数据。

## 构建

```bash
./build_app.sh
open dist/EdgePasteboard.app
```

当前代码可以仅依靠 Apple Command Line Tools 构建。使用 Xcode 26 构建时，应用会在 macOS 26 上直接启用原生 Liquid Glass。

完整的 macOS 26 构建、测试、性能与 14 张界面证据见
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

## 操作

- `⇧⌘V`：显示或隐藏托盘
- `←` / `→`：切换卡片
- `Return`：恢复内容并在已允许事件发布时自动粘贴
- `⌥Return`：纯文本粘贴
- `⌘1`…`⌘9`：快速选择
- `⌘P`：置顶或取消置顶
- `Delete`：删除当前记录
- `Esc`：收起托盘

## 演示模式

使用内置示例数据启动，便于检查界面：

```bash
EDGE_PASTEBOARD_DEMO=1 dist/EdgePasteboard.app/Contents/MacOS/EdgePasteboard
```
