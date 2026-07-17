# Edge Pasteboard v0.2.0

[简体中文](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.0.md) | [English](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.0.en.md) | [繁體中文（香港）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.0.zh-HK.md) | [繁體中文（台灣）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.0.zh-TW.md)

这个版本让 Edge Pasteboard 的整个界面都能使用你熟悉的语言。菜单、首次使用引导、
剪贴板面板、搜索筛选、时间和数量说明、权限提示以及错误信息，都已纳入本地化。

## 本次更新

- 新增简体中文、English、繁體中文（香港）和繁體中文（台灣）四种完整界面语言。
- 跟随 macOS 的系统语言或单独应用语言设置；不支持的语言默认回退到简体中文。
- README 与更新日志也提供四种语言版本，可从文档顶部直接切换。
- “检查更新…”及相关提示已完成本地化，仍然只在用户主动操作时访问 Gitee。
- 更新包继续使用 EdDSA 验签并由 Sparkle 安装，不启用后台检查或静默更新。

## 下载

首次安装请在本 Release 的 Assets 中下载：

- `EdgePasteboard-0.2.0-macOS.dmg`
- `EdgePasteboard-0.2.0-macOS.dmg.sha256`

两个文件放在同一目录后，可以验证安装包是否完整：

```bash
shasum -a 256 -c EdgePasteboard-0.2.0-macOS.dmg.sha256
```

`EdgePasteboard-0.2.0-macOS.zip` 是应用内更新使用的文件，普通安装不需要手动下载
或解压。

## 安装与升级

首次安装时打开 DMG，将应用拖入“应用程序”。如果已经安装 v0.1.4，可以从菜单栏
选择“检查更新…”，确认后由 Sparkle 完成下载、替换和重新启动，历史记录与设置会
保持不变。

v0.1.3 及更早版本还没有应用内更新功能，需要从本 Release 手动下载 DMG 并覆盖
旧版本。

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
