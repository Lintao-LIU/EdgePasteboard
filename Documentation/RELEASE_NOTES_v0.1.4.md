# Edge Pasteboard v0.1.4

这个版本加入了应用内更新。以后不必每次回到 Release 页面下载、挂载 DMG、再手动
覆盖应用；需要时从菜单栏检查一次，确认后即可完成下载、安装和重启。

## 本次更新

- 菜单栏新增“检查更新…”，只有主动点击时才会访问 Gitee 更新源。
- 使用 Sparkle 2 下载、安装并重新启动应用，历史记录和设置不会因覆盖更新而删除。
- 更新清单和 ZIP 更新包均使用 EdDSA 签名，并在解压前完成校验。
- 默认关闭后台自动检查和静默自动安装，不在用户不知情时发起更新请求。
- Release Assets 新增 OTA ZIP 及其 SHA-256 校验文件；DMG 仍是首次安装的推荐方式。

## 下载

首次安装请在本 Release 的 Assets 中下载：

- `EdgePasteboard-0.1.4-macOS.dmg`
- `EdgePasteboard-0.1.4-macOS.dmg.sha256`

两个文件放在同一目录后，可验证安装包完整性：

```bash
shasum -a 256 -c EdgePasteboard-0.1.4-macOS.dmg.sha256
```

`EdgePasteboard-0.1.4-macOS.zip` 由应用内更新功能使用，普通安装无需手动下载或解压。

## 安装与升级

首次安装时打开 DMG，将应用拖入“应用程序”。已经安装支持应用内更新的版本后，
可以从菜单栏选择“检查更新…”，确认两次后应用会完成替换并重新启动。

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
