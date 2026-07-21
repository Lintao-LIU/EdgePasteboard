# Edge Pasteboard v1.0.0

[简体中文](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.0.md) | [English](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.0.en.md) | [繁體中文（香港）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.0.zh-HK.md) | [繁體中文（台灣）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.0.zh-TW.md)

这是 Edge Pasteboard 的首个公开发行版本。它是一款原生、轻量的 macOS 剪贴板历史
工具：只保留这台 Mac 上最近复制过的内容，呼出要快，键盘操作要顺手，也不要求登录。

## 本次发行

- 支持文本、代码、链接、图片和文件历史，并自动识别内容类型。
- 从屏幕边缘呼出托盘，支持搜索、类型筛选、键盘选择、置顶和历史保留策略。
- 可选自动粘贴、登录时启动、暂停记录、本地图片存储和自动清理。
- 菜单栏使用原生 macOS Liquid Glass，并完整支持简体中文、English、繁體中文（香港）和繁體中文（台灣）。
- 通过 Gitee Release 手动检查更新；更新经过 EdDSA 验签后由 Sparkle 安装。

## 下载

首次安装请在本 Release 的 Assets 中下载：

- `EdgePasteboard-1.0.0-macOS.dmg`
- `EdgePasteboard-1.0.0-macOS.dmg.sha256`

两个文件放在同一目录后，可以验证安装包是否完整：

```bash
shasum -a 256 -c EdgePasteboard-1.0.0-macOS.dmg.sha256
```

`EdgePasteboard-1.0.0-macOS.zip` 和对应的 `.sha256` 是应用内更新使用的文件，普通
安装不需要手动下载或解压。

## 安装与升级

首次安装时打开 DMG，将应用拖入“应用程序”。如果已经安装 v0.2.2，可以从菜单栏
选择“检查更新…”，确认后由 Sparkle 完成下载、替换和重新启动，历史记录与设置会
保持不变。

当前安装包尚未使用 Apple Developer ID 签名和公证。首次打开时请右键应用并选择
“打开”；如果仍被拦截，可前往“系统设置 -> 隐私与安全性”选择“仍要打开”。

测试包使用 ad-hoc 签名，更新后 macOS 仍可能要求重新授予剪贴板或辅助功能权限。
自动粘贴不可用时，请在“系统设置 -> 隐私与安全性 -> 辅助功能”中删除旧记录，
再重新添加 `/Applications/EdgePasteboard.app` 并打开开关。

## 系统要求

- macOS 14 或更高版本
- macOS 26 使用系统原生 Liquid Glass；较早系统使用对应版本的原生菜单样式

问题和建议可以提交到
[GitHub Issues](https://github.com/Lintao-LIU/EdgePasteboard/issues) 或
[Gitee Issues](https://gitee.com/beyondego/EdgePasteboard/issues)。
