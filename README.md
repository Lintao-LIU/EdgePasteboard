# Edge Pasteboard

[简体中文](README.md) | [English](README.en.md) | [繁體中文（香港）](README.zh-HK.md) | [繁體中文（台灣）](README.zh-TW.md)

一款原生、轻量的 macOS 剪贴板历史工具。它安静地待在菜单栏，需要时按下
`⇧⌘V`，剪贴板记录就会从屏幕边缘出现。

![Edge Pasteboard 底部托盘](Documentation/Images/tray-bottom.png)

## 下载

[GitHub Releases](https://github.com/Lintao-LIU/EdgePasteboard/releases) | [Gitee Releases](https://gitee.com/beyondego/EdgePasteboard/releases)

从支持应用内更新的版本开始，Release Assets 会提供安装包和更新包：

- `EdgePasteboard-<版本>-macOS.dmg`：安装包
- `EdgePasteboard-<版本>-macOS.dmg.sha256`：SHA-256 校验文件
- `EdgePasteboard-<版本>-macOS.zip`：应用内更新使用，无需手动解压
- `EdgePasteboard-<版本>-macOS.zip.sha256`：更新包的 SHA-256 校验文件

Edge Pasteboard 支持 macOS 14 及以上版本。v1.0.0 是首个公开发行版本；目前安装包
尚未使用 Apple Developer ID 签名和公证。首次启动如果被 macOS 拦截，请右键应用
选择“打开”；仍无法打开时，前往“系统设置 → 隐私与安全性”选择“仍要打开”。

下载 DMG 和校验文件后，可以在终端中确认文件完整性：

```bash
shasum -a 256 -c EdgePasteboard-1.0.0-macOS.dmg.sha256
```

当前公开测试包使用 ad-hoc 签名。由于每次构建后的代码身份都会变化，macOS 可能在
升级后要求重新授予剪贴板或辅助功能权限。这是测试包签名方式的限制；使用同一张
Developer ID 证书签名后，后续更新才能稳定继承这些授权。

## v1.0.0 首次发行

- 原生、轻量的 macOS 剪贴板历史工具，支持文本、代码、链接、图片和文件历史
- 从屏幕边缘呼出托盘，支持搜索、类型筛选、键盘选择、置顶和历史保留策略
- 可选自动粘贴、登录时启动、暂停记录，以及本地图片存储和自动清理
- 菜单栏使用原生 macOS Liquid Glass，并提供简体中文、English、繁體中文（香港）和繁體中文（台灣）
- 通过 Gitee Release 手动检查更新；更新经过 EdDSA 验签后由 Sparkle 安装

完整版本记录见 [CHANGELOG.md](CHANGELOG.md)。

## 为什么写它

这个项目起源于一个很普通的麻烦：在浏览器、终端、IDE 和聊天窗口之间切换时，
经常刚复制完一段内容，就被下一次复制覆盖了。已有工具有的功能很多，但也带来了
账号、同步、订阅和复杂设置；有的窗口又太重，会打断正在做的事。

所以我想做一个更直接的版本：只管好这台 Mac 上最近复制过的东西，呼出要快，
键盘操作要顺手，不要求登录，也不把剪贴板发到别处。Edge Pasteboard 还很年轻，
但它首先是一件自己愿意每天使用的小工具，而不是为了堆功能做出来的展示项目。

## 现在能做什么

- 记录文本、代码、链接、图片和文件，自动识别内容类型
- 从屏幕底部、顶部、左侧或右侧呼出历史托盘
- 搜索历史，并按内容类型快速筛选
- 使用方向键、回车和数字快捷键完成选择与粘贴
- 置顶常用内容；置顶项不受自动过期和数量限制影响
- 自定义保留时间和显示条数，默认保留 30 天、显示最新 200 条
- 可选自动粘贴；不开启辅助功能权限也可以恢复内容到系统剪贴板
- 登录时自动启动，也可以随时暂停记录或一键清空历史
- 从菜单栏主动检查 Gitee Release 更新，确认后自动安装并重新启动
- 界面支持简体中文、English、繁體中文（香港）和繁體中文（台灣），跟随 macOS
  系统或应用语言设置；不支持的语言默认回退到简体中文
- 在 macOS 26 上使用原生 Liquid Glass，较早系统使用系统模糊材质

![Edge Pasteboard 右侧托盘](Documentation/Images/tray-side.png)

## 快捷键

| 快捷键 | 操作 |
| --- | --- |
| `⇧⌘V` | 显示或隐藏剪贴板托盘 |
| `←` / `→` | 切换记录 |
| `Return` | 恢复选中内容；允许辅助功能权限后自动粘贴 |
| `⌥Return` | 以纯文本粘贴 |
| `⌘1` ... `⌘9` | 快速选择前 9 条记录 |
| `⌘P` | 置顶或取消置顶 |
| `Delete` | 删除当前记录 |
| `Esc` | 收起托盘 |

## 隐私与数据

Edge Pasteboard 不包含账号、云同步或网络上传功能。历史记录和图片都保存在本机：

```text
~/Library/Application Support/EdgePasteboard/
```

历史文件带版本、上一版备份和损坏隔离恢复。图片按内容哈希去重，单张上限为
32 MiB / 8000 万像素，图片历史总上限为 512 MiB。删除、清空或自动淘汰记录后，
对应的图片文件也会被清理。

macOS 的剪贴板访问权限用于生成历史；辅助功能权限只在你主动开启“自动粘贴”时需要。
不想继续记录时，可以在菜单栏中暂停，也可以直接清空全部历史。

## 从源码构建

需要 macOS、Xcode 26（或兼容 Swift 6.2 的工具链）以及 Apple Command Line Tools。

```bash
git clone https://github.com/Lintao-LIU/EdgePasteboard.git
cd EdgePasteboard
swift test
./build_app.sh
open dist/EdgePasteboard.app
```

应用使用 Swift 和 AppKit 编写，应用内更新由锁定版本的 Sparkle 2 负责。发布前执行
的构建、测试和安装包检查见 [VERIFICATION.md](Documentation/VERIFICATION.md)，
模块划分见 [ARCHITECTURE.md](Documentation/ARCHITECTURE.md)。

## 打包 Release

维护者可以运行：

```bash
MARKETING_VERSION=1.0.0 \
CURRENT_PROJECT_VERSION=9 \
UPDATE_APPCAST=1 \
Scripts/build_dmg.sh
```

脚本会执行 Release 构建、嵌套代码签名、DMG 创建、挂载自检和校验，并在 `dist/`
中生成可上传到 GitHub 或 Gitee Release Assets 的 DMG、OTA ZIP 及各自的 `.sha256` 文件。
`UPDATE_APPCAST=1` 还会使用钥匙串中的 EdDSA 私钥更新仓库根目录的 `appcast.xml`。
完整发布顺序和密钥备份要求见 [UPDATES.md](Documentation/UPDATES.md)。

配置 Developer ID 和公证凭据后，可生成适合正式公开分发的安装包：

```bash
NOTARYTOOL_PROFILE=EdgePasteboard-Notary Scripts/build_dmg.sh
```

签名、公证以及未来拆分 App Store target 的边界见 [SIGNING.md](SIGNING.md)。

## 反馈与参与

这个项目会优先把基础体验做稳，再考虑增加功能。遇到问题、有改进建议，或者希望
一起完善它，都可以在 [GitHub Issues](https://github.com/Lintao-LIU/EdgePasteboard/issues)
或 [Gitee Issues](https://gitee.com/beyondego/EdgePasteboard/issues) 里直接说；复现步骤、
macOS 版本和截图通常最有帮助。Pull Request 也欢迎，提交前
请先阅读 [CONTRIBUTING.md](CONTRIBUTING.md) 并跑一次 `swift test`。安全问题请按
[SECURITY.md](SECURITY.md) 中的方式私下报告。

## 开源协议

Edge Pasteboard 使用 [MIT License](LICENSE)。你可以使用、修改和分发代码，包括
用于商业项目，但需要保留原版权与协议声明。
