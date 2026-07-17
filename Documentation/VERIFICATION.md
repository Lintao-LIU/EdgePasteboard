# Release Verification

公开 Release 在 macOS 26、Xcode 26 和 Swift 6 严格并发检查下验证，同时保持
macOS 14 最低部署目标。

## 自动检查

```bash
swift test

xcodebuild \
  -project EdgePasteboard.xcodeproj \
  -scheme EdgePasteboard \
  -configuration Debug \
  -destination 'platform=macOS' \
  test

Scripts/build_dmg.sh
```

当前测试覆盖内容分类、历史迁移与损坏恢复、图片配额与清理、文件预览、托盘选择、
真实鼠标单击切换卡片且保持面板可见、授权界面刷新，以及 PostEvent/Accessibility
任一系统授权可启用自动粘贴的回归场景。

在 macOS 26 上运行 UI Test 需要钥匙串中存在有效的 Apple Development 签名身份；
否则系统策略会在测试建立连接前拒绝 ad-hoc 签名的 `XCTRunner`。这不影响 `swift test`、
普通 Xcode 构建或发布脚本，但不能把被系统拒绝的 Runner 记作 UI 测试通过。

`EdgePasteboard-AppStore` scheme 目前只用于沙盒兼容性检查，不属于公开 Release
验证。单一 App target 仍会链接 Sparkle；在拆出不依赖 Sparkle 的独立 target 前，
该配置不能作为可上传 App Store Connect 的产物。

## DMG 检查

`Scripts/build_dmg.sh` 会执行以下检查：

1. 构建 universal macOS Release App。
2. 校验 Info.plist、版本号、Bundle ID 和最低系统版本。
3. 按从内到外的顺序签名 Sparkle helper、Framework 和 App，并验证 designated requirement。
4. 创建 Sparkle OTA ZIP，以及包含 Applications 快捷方式的 DMG。
5. 挂载 DMG，将 App 复制到临时目录并运行剪贴板恢复自检。
6. 为 DMG 和 OTA ZIP 生成各自的 `.sha256` 文件。
7. 传入 `UPDATE_APPCAST=1` 时生成 EdDSA 签名的 `appcast.xml`。

没有 Developer ID 时，脚本生成明确标记的 ad-hoc 测试包。该包未经 Apple 公证，
每次重新构建后 macOS 可能要求重新授予剪贴板和辅助功能权限。

## v0.1.0 验证记录

2026 年 7 月 17 日对公开源码和测试包完成以下检查：

- `swift test`：20 项测试通过。
- Xcode `EdgePasteboard` scheme：21 项测试通过，其中包含应用启动 UI 测试。
- Xcode `EdgePasteboard-AppStore` scheme：App Store 配置构建通过，产物同时包含
  `arm64` 和 `x86_64`。
- DMG 挂载、Applications 快捷方式、代码签名完整性和剪贴板恢复自检通过。
- Bundle ID：`io.gitee.beyondego.edgepasteboard`；最低系统版本：macOS 14.0。
- DMG：`EdgePasteboard-0.1.0-macOS.dmg`，1,597,718 字节。
- SHA-256：`b73cc14e94014acc0b44640b9784eebc66cb8b23cc44ee3d9ebae755bdcbb98a`。

该 DMG 使用 ad-hoc 签名，未提交 Apple 公证，仅作为公开测试包提供。正式分发前仍需
使用 Developer ID Application 证书签名并完成公证。
