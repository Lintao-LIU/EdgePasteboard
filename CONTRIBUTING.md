# Contributing

感谢你愿意改进 Edge Pasteboard。小修复可以直接提交 Pull Request；涉及交互、数据格式、
权限或分发方式的较大改动，建议先开 Issue 对齐范围。

## 开发环境

- macOS 14 或更高版本
- Xcode 26，或兼容 Swift 6.2 的工具链
- Apple Command Line Tools

## 提交前检查

```bash
swift test
xcodebuild -project EdgePasteboard.xcodeproj \
  -scheme EdgePasteboard \
  -configuration Debug \
  -destination 'platform=macOS' \
  test
```

请保持改动聚焦，并为行为变化补充测试。不要提交构建产物、签名证书、开发者账号信息、
个人 Xcode 设置或包含真实剪贴板内容的截图。

## Pull Request

请在描述中说明问题、解决方式、验证结果，以及用户可见的行为变化。界面改动可附经过
脱敏的前后截图；权限或数据迁移改动应写清失败和回退路径。
