# Edge Pasteboard v0.1.3

这是一次针对鼠标点击的修复发布。`v0.1.2` 已经区分了“选中”和“粘贴”，但托盘窗口
仍可能没有接住鼠标，导致卡片无法选中、托盘关闭，甚至点击落到桌面或其他应用。

## 本次更新

- 托盘改为正常激活并明确接收鼠标的浮层窗口，点击不再穿透到底层应用。
- 单击卡片只切换选中项并保持托盘显示。
- 面板内部的焦点变化不再触发关闭。
- 双击卡片或按 `Return` 执行粘贴的交互保持不变。

## 下载

请在本 Release 的 Assets 中下载：

- `EdgePasteboard-0.1.3-macOS.dmg`
- `EdgePasteboard-0.1.3-macOS.dmg.sha256`

两个文件放在同一目录后，可验证安装包完整性：

```bash
shasum -a 256 -c EdgePasteboard-0.1.3-macOS.dmg.sha256
```

## 安装与升级

退出正在运行的 Edge Pasteboard，打开 DMG，将应用拖入“应用程序”并选择替换。
历史记录保存在 `~/Library/Application Support/EdgePasteboard/`，正常覆盖安装不会
删除历史。

当前提供的是未经 Apple Developer ID 签名和公证的公开测试包。首次打开时请右键
应用并选择“打开”；如果仍被拦截，可前往“系统设置 -> 隐私与安全性”选择
“仍要打开”。

测试包使用 ad-hoc 签名，更新后 macOS 可能要求重新授予剪贴板或辅助功能权限。
自动粘贴不可用时，请在“系统设置 -> 隐私与安全性 -> 辅助功能”中删除旧记录，
再重新添加 `/Applications/EdgePasteboard.app` 并打开开关。

## 系统要求

- macOS 14 或更高版本
- 原生 Liquid Glass 需要 macOS 26；较早系统会自动使用系统模糊材质

问题和建议可以直接提交到
[Gitee Issues](https://gitee.com/beyondego/EdgePasteboard/issues)。
