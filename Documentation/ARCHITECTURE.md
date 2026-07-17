# Architecture

Edge Pasteboard 是一个 Swift 6 + AppKit 菜单栏应用。源码同时由 Swift Package
Manager 和 Xcode App target 使用，不引入第三方运行时依赖。

## 目录

- `Sources/EdgePasteboard/`：应用源码
- `Tests/EdgePasteboardTests/`：模型、存储、授权状态和 AppKit 组件测试
- `UITests/EdgePasteboardUITests/`：应用启动测试
- `Resources/`：Info.plist、AppIcon asset catalog 和图标源文件
- `Config/`：直接分发与 App Store 的构建配置和 entitlements
- `Scripts/`：DMG 构建、签名、公证与自检
- `Documentation/`：面向贡献者的结构、验证说明和公开截图

## 源码职责

### 应用生命周期

- `AppDelegate.swift`：生命周期和核心依赖装配
- `AppDelegateStatusMenu.swift`：菜单创建及状态展示
- `AppDelegateAutomaticPaste.swift`：自动粘贴流程与授权状态联动
- `AppDelegateMenuActions.swift`：菜单命令、系统设置和登录项
- `AppDelegatePresentation.swift`：首次引导和界面呈现
- `AppDelegateWorkspace.swift`：前台应用跟踪和延迟初始化

### 剪贴板领域

- `ClipboardMonitor.swift`：剪贴板变化监听、捕获、恢复和历史策略调用
- `ClipboardModel.swift`：内容模型、分类、图片存储和历史文件
- `HistoryPolicy.swift`：保留时间、数量限制和用户偏好
- `AutomaticPasteAuthorization.swift`：PostEvent 与 Accessibility 授权的统一判断

### 托盘界面

- `ClipboardTray.swift`：边缘位置、面板外壳和玻璃容器
- `ClipboardCardSupport.swift`：来源图标、文件图标和图片缩略图加载
- `ClipboardCardItem.swift`：历史卡片及不同内容类型的卡片正文
- `ClipboardTrayViewController.swift`：搜索、筛选、选择和键盘操作
- `ClipboardPanelController.swift`：面板定位、显示、隐藏和事件监控

## 构建路径

`Package.swift` 提供快速的命令行构建和单元测试。Xcode 工程负责完整 App bundle、
资源、UI 测试、Archive 以及直接分发/App Store 两套配置。两条路径共享同一个
`Sources/EdgePasteboard`，不会维护两份业务源码。
