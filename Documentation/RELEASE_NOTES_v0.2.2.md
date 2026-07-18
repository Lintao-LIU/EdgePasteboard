# Edge Pasteboard v0.2.2

[简体中文](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.2.md) | [English](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.2.en.md) | [繁體中文（香港）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.2.zh-HK.md) | [繁體中文（台灣）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.2.zh-TW.md)

这个版本把状态栏菜单重新整理得更像一个原生 macOS 工具：继续使用系统
Liquid Glass，同时减少重复文字，让常用设置更容易找到和确认。

## 本次更新

- 状态栏菜单继续使用 macOS 原生 Liquid Glass，自动适配深浅色、降低透明度和增强对比度。
- 菜单按主要操作、偏好设置和帮助重新分组，查找常用功能更直接。
- “记录剪贴板历史”、自动粘贴、操作音效和登录启动使用稳定标题，由系统勾选显示当前状态。
- “清空历史…”移入“历史记录”子菜单，避免与帮助和更新操作混在一起。
- 每次打开菜单时重新检测权限、登录启动及其他动态状态。
- 语言、停靠位置、历史保留时间和数量限制使用系统单选语义，当前选项更清楚。

## 下载

首次安装请在本 Release 的 Assets 中下载：

- `EdgePasteboard-0.2.2-macOS.dmg`
- `EdgePasteboard-0.2.2-macOS.dmg.sha256`

两个文件放在同一目录后，可以验证安装包是否完整：

```bash
shasum -a 256 -c EdgePasteboard-0.2.2-macOS.dmg.sha256
```

`EdgePasteboard-0.2.2-macOS.zip` 是应用内更新使用的文件，普通安装不需要手动下载
或解压。

## 安装与升级

首次安装时打开 DMG，将应用拖入“应用程序”。如果已经安装 v0.2.1，可以从菜单栏
选择“检查更新…”，确认后由 Sparkle 完成下载、替换和重新启动，历史记录与设置会
保持不变。

当前提供的是未经 Apple Developer ID 签名和公证的公开测试包。首次打开时请右键
应用并选择“打开”；如果仍被拦截，可前往“系统设置 -> 隐私与安全性”选择
“仍要打开”。

测试包使用 ad-hoc 签名，更新后 macOS 仍可能要求重新授予剪贴板或辅助功能权限。
自动粘贴不可用时，请在“系统设置 -> 隐私与安全性 -> 辅助功能”中删除旧记录，
再重新添加 `/Applications/EdgePasteboard.app` 并打开开关。

## 系统要求

- macOS 14 或更高版本
- macOS 26 使用系统原生 Liquid Glass；较早系统使用对应版本的原生菜单样式

问题和建议可以直接提交到
[Gitee Issues](https://gitee.com/beyondego/EdgePasteboard/issues)。
