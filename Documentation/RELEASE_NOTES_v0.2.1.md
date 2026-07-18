# Edge Pasteboard v0.2.1

[简体中文](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.1.md) | [English](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.1.en.md) | [繁體中文（香港）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.1.zh-HK.md) | [繁體中文（台灣）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.1.zh-TW.md)

这个版本把语言切换直接放进了软件。无需再到系统设置修改应用语言，可以随时从
菜单栏选择界面语言。

## 本次更新

- 菜单栏新增“语言”子菜单。
- 提供“跟随系统”、简体中文、English、繁體中文（香港）和繁體中文（台灣）五种选择。
- 切换后自动重新启动应用，让菜单、剪贴板面板和提示立即使用所选语言。
- Sparkle 更新界面会同步使用所选语言，手动检查和安装更新时不会混用系统语言。
- 更新仍需从菜单栏手动触发，不启用后台检查或静默安装。

## 下载

首次安装请在本 Release 的 Assets 中下载：

- `EdgePasteboard-0.2.1-macOS.dmg`
- `EdgePasteboard-0.2.1-macOS.dmg.sha256`

两个文件放在同一目录后，可以验证安装包是否完整：

```bash
shasum -a 256 -c EdgePasteboard-0.2.1-macOS.dmg.sha256
```

`EdgePasteboard-0.2.1-macOS.zip` 是应用内更新使用的文件，普通安装不需要手动下载
或解压。

## 安装与升级

首次安装时打开 DMG，将应用拖入“应用程序”。如果已经安装 v0.2.0，可以从菜单栏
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
- 原生 Liquid Glass 需要 macOS 26；较早系统会自动使用系统模糊材质

问题和建议可以直接提交到
[Gitee Issues](https://gitee.com/beyondego/EdgePasteboard/issues)。
