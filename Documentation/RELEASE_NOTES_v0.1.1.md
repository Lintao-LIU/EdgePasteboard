# Edge Pasteboard v0.1.1

这是一次聚焦日常手感的更新：卡片切换更及时，文本预览更实用，macOS 26 上的
Liquid Glass 也有了更清楚的层次。

## 本次更新

- 鼠标单击卡片会立即选中，不再因为等待双击识别而延迟约 1 秒。
- 文本、链接和代码卡片最多显示 4 行，长内容自然换行并在末行省略。
- macOS 26 使用分层原生 Liquid Glass：托盘保持清透，每张卡片拥有独立玻璃面，
  背景透色和选中反馈更明显。
- macOS 14 至 25 继续使用系统模糊材质；开启“减少透明度”时仍会自动降低透明效果。

## 下载

请在本 Release 的 Assets 中下载：

- `EdgePasteboard-0.1.1-macOS.dmg`
- `EdgePasteboard-0.1.1-macOS.dmg.sha256`

两个文件放在同一目录后，可验证安装包完整性：

```bash
shasum -a 256 -c EdgePasteboard-0.1.1-macOS.dmg.sha256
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
