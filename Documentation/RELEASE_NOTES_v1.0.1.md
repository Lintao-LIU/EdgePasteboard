# Edge Pasteboard v1.0.1

[简体中文](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.1.md) | [English](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.1.en.md) | [繁體中文（香港）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.1.zh-HK.md) | [繁體中文（台灣）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.1.zh-TW.md)

这是一个聚焦剪贴板卡片鼠标交互和长文本预览的补丁版本。

## 修复

- 修复鼠标悬停在文本预览后，输入光标仍然残留的问题。
- 修复文本预览抢占鼠标事件，导致无法切换其他卡片的问题。
- 修复点击长文本后进入交互状态并遮挡卡片底部复制时间的问题。
- 长文本保持最多四行预览，完整内容通过提示查看，卡片高度保持稳定。

## 下载

首次安装或手动升级请下载：

- `EdgePasteboard-1.0.1-macOS.dmg`
- `EdgePasteboard-1.0.1-macOS.dmg.sha256`

验证安装包：

```bash
shasum -a 256 -c EdgePasteboard-1.0.1-macOS.dmg.sha256
```

`EdgePasteboard-1.0.1-macOS.zip` 和对应的 `.sha256` 供应用内更新使用，普通安装不需要手动下载或解压缩。

## 安装与升级

首次安装时打开 DMG，将应用拖入“应用程序”。如果已经安装 v1.0.0，可以从菜单栏选择“检查更新…”，确认后由 Sparkle 完成下载、替换和重新启动，历史记录与设置会保持不变。

当前安装包仍使用 ad-hoc 签名，尚未使用 Apple Developer ID 签名和公证。首次打开时请右键应用并选择“打开”；如果仍被拦截，可前往“系统设置 -> 隐私与安全性”选择“仍要打开”。升级后 macOS 可能要求重新授予剪贴板或辅助功能权限。

## 系统要求

- macOS 14 或更高版本
- macOS 26 使用系统原生 Liquid Glass；较早系统使用对应版本的原生菜单样式
