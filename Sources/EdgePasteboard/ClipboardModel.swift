import Foundation
import UniformTypeIdentifiers

enum ClipboardKind: String, Codable, CaseIterable, Sendable {
    case text
    case code
    case link
    case image
    case file

    var title: String {
        switch self {
        case .text: "文本"
        case .code: "代码"
        case .link: "链接"
        case .image: "图片"
        case .file: "文件"
        }
    }

    var symbolName: String {
        switch self {
        case .text: "text.alignleft"
        case .code: "chevron.left.forwardslash.chevron.right"
        case .link: "link"
        case .image: "photo"
        case .file: "doc"
        }
    }
}

struct ClipboardItem: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    let kind: ClipboardKind
    let title: String
    let content: String
    let sourceApplication: String
    let sourceBundleIdentifier: String?
    let createdAt: Date
    var imagePNGData: Data?
    var imageFileName: String? = nil
    let filePath: String?
    var fileBookmarkData: Data? = nil
    var isPinned: Bool

    var fingerprint: String {
        let imageToken = imageFileName
            ?? imagePNGData.map { "\($0.count):\($0.prefix(48).base64EncodedString())" }
            ?? ""
        return "\(kind.rawValue)|\(content)|\(filePath ?? "")|\(imageToken)"
    }

    var relativeTime: String {
        let seconds = max(0, Int(Date().timeIntervalSince(createdAt)))
        if seconds < 60 { return "刚刚" }
        if seconds < 3_600 { return "\(seconds / 60) 分钟前" }
        if seconds < 86_400 { return "\(seconds / 3_600) 小时前" }
        return createdAt.formatted(date: .abbreviated, time: .omitted)
    }

    var displayTitle: String {
        if kind == .file, let filePath {
            return URL(fileURLWithPath: filePath).lastPathComponent
        }
        return title
    }

    var previewText: String {
        switch kind {
        case .image:
            return "图片预览"
        case .file:
            return filePath.map { URL(fileURLWithPath: $0).lastPathComponent } ?? content
        default:
            return content
        }
    }

    var fileIsAvailable: Bool {
        guard kind == .file, let filePath else { return false }
        return FileManager.default.fileExists(atPath: filePath)
    }

    var isPreviewableImageFile: Bool {
        guard kind == .file,
              let filePath,
              !filePath.isEmpty else { return false }
        let pathExtension = URL(fileURLWithPath: filePath).pathExtension
        guard !pathExtension.isEmpty,
              let type = UTType(filenameExtension: pathExtension) else { return false }
        return type.conforms(to: .image)
    }
}

enum ClipboardImageStorage {
    static var directoryURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("EdgePasteboard", isDirectory: true)
            .appendingPathComponent("Images", isDirectory: true)
    }

    static func prepareDirectory() {
        try? FileManager.default.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true
        )
    }

    static func store(_ data: Data, id: UUID, fileExtension: String = "png") -> String? {
        prepareDirectory()
        let safeExtension = fileExtension.lowercased().filter { $0.isLetter || $0.isNumber }
        let name = "\(id.uuidString).\(safeExtension.isEmpty ? "data" : safeExtension)"
        do {
            try data.write(to: directoryURL.appendingPathComponent(name), options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    static func data(for item: ClipboardItem) -> Data? {
        if let data = item.imagePNGData { return data }
        guard let fileName = item.imageFileName else { return nil }
        return try? Data(
            contentsOf: directoryURL.appendingPathComponent(fileName),
            options: .mappedIfSafe
        )
    }

    static func removeFiles(except retainedNames: Set<String>) {
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: nil
        ) else { return }
        for file in files where !retainedNames.contains(file.lastPathComponent) {
            try? FileManager.default.removeItem(at: file)
        }
    }
}

enum ClipboardClassifier {
    static func kind(for text: String) -> ClipboardKind {
        if isLink(text) { return .link }
        if looksLikeCode(text) { return .code }
        return .text
    }

    private static func isLink(_ text: String) -> Bool {
        guard text.count < 2_048, let url = URL(string: text) else { return false }
        return url.scheme == "http" || url.scheme == "https"
    }

    private static func looksLikeCode(_ text: String) -> Bool {
        let markers = ["func ", "let ", "var ", "const ", "class ", "struct ", "import ", "=>", "{", "}"]
        let matches = markers.filter(text.contains).count
        return text.contains("\n") && matches >= 2 || matches >= 3
    }
}

enum DemoContent {
    static func items(now: Date = Date(), imageData: Data? = nil) -> [ClipboardItem] {
        [
            ClipboardItem(
                id: UUID(), kind: .text,
                title: "随时找回刚刚复制的内容",
                content: "随时找回刚刚复制的内容。\n历史仅保存在这台 Mac。",
                sourceApplication: "Safari", sourceBundleIdentifier: "com.apple.Safari",
                createdAt: now.addingTimeInterval(-18), imagePNGData: nil,
                filePath: nil, isPinned: false
            ),
            ClipboardItem(
                id: UUID(), kind: .code, title: "Swift 示例",
                content: "func paste(_ item: ClipboardItem) {\n    pasteboard.write(item)\n}",
                sourceApplication: "Xcode", sourceBundleIdentifier: "com.apple.dt.Xcode",
                createdAt: now.addingTimeInterval(-110),
                imagePNGData: nil, filePath: nil, isPinned: true
            ),
            ClipboardItem(
                id: UUID(), kind: .link, title: "Apple Design Resources",
                content: "https://developer.apple.com/design/",
                sourceApplication: "Safari", sourceBundleIdentifier: "com.apple.Safari",
                createdAt: now.addingTimeInterval(-260), imagePNGData: nil,
                filePath: nil, isPinned: false
            ),
            ClipboardItem(
                id: UUID(), kind: .image, title: "蓝紫渐变示例",
                content: "图片 640 × 360", sourceApplication: "预览",
                sourceBundleIdentifier: "com.apple.Preview",
                createdAt: now.addingTimeInterval(-420), imagePNGData: imageData,
                filePath: nil, isPinned: false
            ),
            ClipboardItem(
                id: UUID(), kind: .file, title: "Finder.app",
                content: "Finder.app", sourceApplication: "访达",
                sourceBundleIdentifier: "com.apple.finder", createdAt: now.addingTimeInterval(-760),
                imagePNGData: nil, filePath: "/System/Library/CoreServices/Finder.app",
                isPinned: false
            ),
            ClipboardItem(
                id: UUID(), kind: .text, title: "多行文本",
                content: "底部默认停靠\n支持键盘完整操作\n减少动态效果与透明度",
                sourceApplication: "备忘录", sourceBundleIdentifier: "com.apple.Notes",
                createdAt: now.addingTimeInterval(-1_040),
                imagePNGData: nil, filePath: nil, isPinned: false
            ),
            ClipboardItem(
                id: UUID(), kind: .file, title: "产品路线图.pdf",
                content: "/Users/Shared/产品路线图.pdf", sourceApplication: "访达",
                sourceBundleIdentifier: "com.apple.finder", createdAt: now.addingTimeInterval(-1_580),
                imagePNGData: nil, filePath: "/Users/Shared/产品路线图.pdf",
                isPinned: false
            ),
            ClipboardItem(
                id: UUID(), kind: .text, title: "全局快捷键",
                content: "⇧⌘V 打开剪贴板；⌘1 至 ⌘9 快速选择。",
                sourceApplication: "终端", sourceBundleIdentifier: "com.apple.Terminal",
                createdAt: now.addingTimeInterval(-1_920),
                imagePNGData: nil, filePath: nil, isPinned: false
            )
        ]
    }
}

final class HistoryStore: @unchecked Sendable {
    private let fileURL: URL
    private let queue = DispatchQueue(label: "com.codex.edgepasteboard.history", qos: .utility)

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let directory = appSupport.appendingPathComponent("EdgePasteboard", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        ClipboardImageStorage.prepareDirectory()
        fileURL = directory.appendingPathComponent("history.json")
    }

    func load() -> [ClipboardItem] {
        guard let data = try? Data(contentsOf: fileURL) else {
            ClipboardImageStorage.removeFiles(except: [])
            return []
        }
        guard var decoded = try? JSONDecoder().decode([ClipboardItem].self, from: data) else {
            return []
        }
        var migratedLegacyImages = false
        for index in decoded.indices {
            guard decoded[index].imageFileName == nil,
                  let imageData = decoded[index].imagePNGData,
                  let fileName = ClipboardImageStorage.store(imageData, id: decoded[index].id) else {
                continue
            }
            decoded[index].imageFileName = fileName
            decoded[index].imagePNGData = nil
            migratedLegacyImages = true
        }
        if migratedLegacyImages { save(decoded) }
        ClipboardImageStorage.removeFiles(
            except: Set(decoded.compactMap(\.imageFileName))
        )
        return decoded
    }

    func save(_ items: [ClipboardItem]) {
        var snapshot = Array(items.prefix(200))
        for index in snapshot.indices {
            guard snapshot[index].imageFileName == nil,
                  let imageData = snapshot[index].imagePNGData,
                  let fileName = ClipboardImageStorage.store(imageData, id: snapshot[index].id) else {
                continue
            }
            snapshot[index].imageFileName = fileName
            snapshot[index].imagePNGData = nil
        }
        let target = fileURL
        let persistedSnapshot = snapshot
        queue.async {
            guard let data = try? JSONEncoder().encode(persistedSnapshot) else { return }
            try? data.write(to: target, options: [.atomic])
        }
    }
}
