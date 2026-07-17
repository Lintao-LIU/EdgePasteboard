import CryptoKit
import Foundation
import ImageIO
import os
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
    var imageContentHash: String? = nil
    var imageByteCount: Int? = nil
    let filePath: String?
    var fileBookmarkData: Data? = nil
    var isPinned: Bool

    var fingerprint: String {
        let imageToken = imageContentHash
            ?? imagePNGData.map(ClipboardImageStorage.contentHash)
            ?? imageFileName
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

enum ClipboardImageStoreFailure: Equatable, Sendable {
    case tooLarge
    case invalidImage
    case storageLimitReached
    case writeFailed

    var userMessage: String {
        switch self {
        case .tooLarge: "图片过大，未加入剪贴板历史"
        case .invalidImage: "无法读取这张图片，未加入剪贴板历史"
        case .storageLimitReached: "图片历史已达到 512 MB 上限，请删除部分图片后重试"
        case .writeFailed: "图片保存失败，未加入剪贴板历史"
        }
    }
}

struct ClipboardImageReference: Sendable {
    let fileName: String
    let contentHash: String
    let byteCount: Int
}

struct ClipboardImageStoreResult: Sendable {
    let reference: ClipboardImageReference?
    let evictedFileNames: Set<String>
    let failure: ClipboardImageStoreFailure?
}

enum ClipboardImageStorage {
    static let maximumSingleImageBytes = 32 * 1_024 * 1_024
    static let maximumPixelCount = 80_000_000
    static let maximumStoredBytes = 512 * 1_024 * 1_024
    private static let lock = NSLock()

    static var directoryURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("EdgePasteboard", isDirectory: true)
            .appendingPathComponent("Images", isDirectory: true)
    }

    static func contentHash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    static func prepareDirectory(at directoryURL: URL = directoryURL) {
        do {
            try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o700],
                ofItemAtPath: directoryURL.path
            )
        } catch {
            Logger.storage.error("Unable to prepare image directory: \(error.localizedDescription, privacy: .public)")
        }
    }

    static func store(
        _ data: Data,
        fileExtension: String = "png",
        at directoryURL: URL = directoryURL,
        protectedFileNames: Set<String> = [],
        storageLimitBytes: Int = maximumStoredBytes
    ) -> ClipboardImageStoreResult {
        guard data.count <= maximumSingleImageBytes else {
            return ClipboardImageStoreResult(reference: nil, evictedFileNames: [], failure: .tooLarge)
        }
        guard hasAcceptableDimensions(data) else {
            return ClipboardImageStoreResult(reference: nil, evictedFileNames: [], failure: .invalidImage)
        }

        lock.lock()
        defer { lock.unlock() }
        prepareDirectory(at: directoryURL)

        let safeExtension = fileExtension.lowercased().filter { $0.isLetter || $0.isNumber }
        let hash = contentHash(data)
        let name = "\(hash).\(safeExtension.isEmpty ? "data" : safeExtension)"
        let target = directoryURL.appendingPathComponent(name)
        let alreadyExists = FileManager.default.fileExists(atPath: target.path)
        do {
            if !alreadyExists {
                try data.write(to: target, options: .atomic)
                try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: target.path)
            } else {
                try? FileManager.default.setAttributes(
                    [.modificationDate: Date()],
                    ofItemAtPath: target.path
                )
            }
        } catch {
            Logger.storage.error("Unable to store clipboard image: \(error.localizedDescription, privacy: .public)")
            return ClipboardImageStoreResult(reference: nil, evictedFileNames: [], failure: .writeFailed)
        }

        let protected = protectedFileNames.union([name])
        let evicted = enforceQuotaLocked(
            at: directoryURL,
            protectedFileNames: protected,
            maximumBytes: storageLimitBytes
        )
        let total = directoryByteCountLocked(at: directoryURL)
        if total > storageLimitBytes, !alreadyExists {
            try? FileManager.default.removeItem(at: target)
            return ClipboardImageStoreResult(
                reference: nil,
                evictedFileNames: evicted,
                failure: .storageLimitReached
            )
        }

        return ClipboardImageStoreResult(
            reference: ClipboardImageReference(
                fileName: name,
                contentHash: hash,
                byteCount: data.count
            ),
            evictedFileNames: evicted,
            failure: nil
        )
    }

    static func data(for item: ClipboardItem, at directoryURL: URL = directoryURL) -> Data? {
        if let data = item.imagePNGData { return data }
        guard let fileName = item.imageFileName else { return nil }
        lock.lock()
        defer { lock.unlock() }
        let target = directoryURL.appendingPathComponent(fileName)
        guard let data = try? Data(contentsOf: target, options: .mappedIfSafe) else { return nil }
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: target.path)
        return data
    }

    static func fileExists(_ fileName: String, at directoryURL: URL = directoryURL) -> Bool {
        FileManager.default.fileExists(atPath: directoryURL.appendingPathComponent(fileName).path)
    }

    static func removeFiles(
        named names: Set<String>,
        at directoryURL: URL = directoryURL,
        modifiedNoLaterThan cutoff: Date? = nil
    ) {
        guard !names.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }
        for name in names {
            let target = directoryURL.appendingPathComponent(name)
            if let cutoff,
               let attributes = try? FileManager.default.attributesOfItem(atPath: target.path),
               let modificationDate = attributes[.modificationDate] as? Date,
               modificationDate > cutoff {
                continue
            }
            try? FileManager.default.removeItem(at: target)
        }
    }

    static func removeFiles(
        except retainedNames: Set<String>,
        at directoryURL: URL = directoryURL,
        preservingFilesModifiedAfter cutoff: Date? = nil
    ) {
        lock.lock()
        defer { lock.unlock() }
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: nil
        ) else { return }
        for file in files where !retainedNames.contains(file.lastPathComponent) {
            if let cutoff,
               let attributes = try? FileManager.default.attributesOfItem(atPath: file.path),
               let modificationDate = attributes[.modificationDate] as? Date,
               modificationDate > cutoff {
                continue
            }
            try? FileManager.default.removeItem(at: file)
        }
    }

    private static func hasAcceptableDimensions(_ data: Data) -> Bool {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)
                as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? NSNumber,
              let height = properties[kCGImagePropertyPixelHeight] as? NSNumber else {
            return false
        }
        let pixelCount = width.int64Value * height.int64Value
        return pixelCount > 0 && pixelCount <= Int64(maximumPixelCount)
    }

    private static func enforceQuotaLocked(
        at directoryURL: URL,
        protectedFileNames: Set<String>,
        maximumBytes: Int
    ) -> Set<String> {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey]
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        ) else { return [] }

        var entries: [(url: URL, size: Int, date: Date)] = []
        for file in files {
            guard let values = try? file.resourceValues(forKeys: keys),
                  values.isRegularFile == true else { continue }
            entries.append((file, values.fileSize ?? 0, values.contentModificationDate ?? .distantPast))
        }

        var total = entries.reduce(0) { $0 + $1.size }
        var evicted: Set<String> = []
        for entry in entries
            .filter({ !protectedFileNames.contains($0.url.lastPathComponent) })
            .sorted(by: { $0.date < $1.date }) where total > maximumBytes {
            guard (try? FileManager.default.removeItem(at: entry.url)) != nil else { continue }
            total -= entry.size
            evicted.insert(entry.url.lastPathComponent)
        }
        return evicted
    }

    private static func directoryByteCountLocked(at directoryURL: URL) -> Int {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .isRegularFileKey]
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        ) else { return 0 }
        return files.reduce(into: 0) { total, file in
            guard let values = try? file.resourceValues(forKeys: keys),
                  values.isRegularFile == true else { return }
            total += values.fileSize ?? 0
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

enum HistoryRecoveryStatus: Equatable, Sendable {
    case restoredBackup
    case startedEmptyAfterCorruption

    var userMessage: String {
        switch self {
        case .restoredBackup: "历史文件损坏，已自动从备份恢复"
        case .startedEmptyAfterCorruption: "历史文件损坏且无法恢复，原文件已保留供排查"
        }
    }
}

struct HistoryLoadResult: Sendable {
    let items: [ClipboardItem]
    let recoveryStatus: HistoryRecoveryStatus?
}

private struct HistoryEnvelope: Codable, Sendable {
    static let currentSchemaVersion = 2

    let schemaVersion: Int
    let savedAt: Date
    let items: [ClipboardItem]
}

final class HistoryStore: @unchecked Sendable {
    private let directoryURL: URL
    private let imageDirectoryURL: URL
    private let fileURL: URL
    private let backupURL: URL
    private let queue = DispatchQueue(label: "com.codex.edgepasteboard.history", qos: .utility)

    init(directoryURL: URL? = nil) {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let directory = directoryURL
            ?? appSupport.appendingPathComponent("EdgePasteboard", isDirectory: true)
        self.directoryURL = directory
        imageDirectoryURL = directory.appendingPathComponent("Images", isDirectory: true)
        fileURL = directory.appendingPathComponent("history.json")
        backupURL = directory.appendingPathComponent("history.backup.json")
        prepareDirectory()
    }

    func load() -> [ClipboardItem] {
        loadResult().items
    }

    func loadResult() -> HistoryLoadResult {
        queue.sync { loadLocked() }
    }

    func save(_ items: [ClipboardItem]) {
        let snapshot = Array(items.prefix(2_000))
        queue.async { [self] in
            do {
                let persisted = prepareForPersistenceLocked(snapshot)
                try persistLocked(persisted, backupExisting: true)
            } catch {
                Logger.storage.error("Unable to save history: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    func flush() {
        queue.sync {}
    }

    private func prepareDirectory() {
        do {
            try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o700],
                ofItemAtPath: directoryURL.path
            )
            ClipboardImageStorage.prepareDirectory(at: imageDirectoryURL)
        } catch {
            Logger.storage.error("Unable to prepare history directory: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func loadLocked() -> HistoryLoadResult {
        let loadBeganAt = Date()
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            ClipboardImageStorage.removeFiles(
                except: [],
                at: imageDirectoryURL,
                preservingFilesModifiedAfter: loadBeganAt
            )
            return HistoryLoadResult(items: [], recoveryStatus: nil)
        }

        if let data = try? Data(contentsOf: fileURL),
           let decoded = decodeHistory(data) {
            let migrated = migrateImagesLocked(decoded.items)
            if decoded.wasLegacy || migrated.didChange {
                do {
                    try persistLocked(migrated.items, backupExisting: true)
                } catch {
                    Logger.storage.error("Unable to persist migrated history: \(error.localizedDescription, privacy: .public)")
                }
            }
            ClipboardImageStorage.removeFiles(
                except: Set(migrated.items.compactMap(\.imageFileName)),
                at: imageDirectoryURL,
                preservingFilesModifiedAfter: loadBeganAt
            )
            return HistoryLoadResult(items: migrated.items, recoveryStatus: nil)
        }

        let quarantineSuffix = quarantineCorruptPrimaryLocked()
        if let backupData = try? Data(contentsOf: backupURL),
           let decodedBackup = decodeHistory(backupData) {
            let migrated = migrateImagesLocked(decodedBackup.items)
            do {
                try persistLocked(migrated.items, backupExisting: false)
            } catch {
                Logger.storage.error("Unable to restore primary history: \(error.localizedDescription, privacy: .public)")
            }
            ClipboardImageStorage.removeFiles(
                except: Set(migrated.items.compactMap(\.imageFileName)),
                at: imageDirectoryURL,
                preservingFilesModifiedAfter: loadBeganAt
            )
            return HistoryLoadResult(items: migrated.items, recoveryStatus: .restoredBackup)
        }

        quarantineImagesLocked(suffix: quarantineSuffix)
        return HistoryLoadResult(items: [], recoveryStatus: .startedEmptyAfterCorruption)
    }

    private func decodeHistory(_ data: Data) -> (items: [ClipboardItem], wasLegacy: Bool)? {
        let decoder = JSONDecoder()
        if let envelope = try? decoder.decode(HistoryEnvelope.self, from: data),
           (1...HistoryEnvelope.currentSchemaVersion).contains(envelope.schemaVersion) {
            return (envelope.items, envelope.schemaVersion < HistoryEnvelope.currentSchemaVersion)
        }
        if let legacyItems = try? decoder.decode([ClipboardItem].self, from: data) {
            return (legacyItems, true)
        }
        return nil
    }

    private func migrateImagesLocked(
        _ input: [ClipboardItem]
    ) -> (items: [ClipboardItem], didChange: Bool) {
        var output: [ClipboardItem] = []
        var evictedNames: Set<String> = []
        var protectedNames = Set(input.filter(\.isPinned).compactMap(\.imageFileName))
        var didChange = false

        for var item in input {
            guard item.kind == .image else {
                output.append(item)
                continue
            }
            let existingName = item.imageFileName
            let imageData = item.imagePNGData ?? existingName.flatMap {
                try? Data(contentsOf: imageDirectoryURL.appendingPathComponent($0), options: .mappedIfSafe)
            }
            guard let imageData else {
                didChange = true
                continue
            }

            if item.imageContentHash != nil,
               item.imageByteCount != nil,
               let existingName,
               ClipboardImageStorage.fileExists(existingName, at: imageDirectoryURL) {
                output.append(item)
                continue
            }

            let fileExtension = existingName.map {
                URL(fileURLWithPath: $0).pathExtension
            }.flatMap { $0.isEmpty ? nil : $0 } ?? "png"
            if let existingName { protectedNames.remove(existingName) }
            let result = ClipboardImageStorage.store(
                imageData,
                fileExtension: fileExtension,
                at: imageDirectoryURL,
                protectedFileNames: protectedNames
            )
            evictedNames.formUnion(result.evictedFileNames)
            guard let reference = result.reference else {
                didChange = true
                continue
            }
            item.imagePNGData = nil
            item.imageFileName = reference.fileName
            item.imageContentHash = reference.contentHash
            item.imageByteCount = reference.byteCount
            if item.isPinned { protectedNames.insert(reference.fileName) }
            output.append(item)
            didChange = true
        }

        if !evictedNames.isEmpty {
            output.removeAll { item in
                item.imageFileName.map(evictedNames.contains) ?? false
            }
            didChange = true
        }
        return (output, didChange)
    }

    private func prepareForPersistenceLocked(_ input: [ClipboardItem]) -> [ClipboardItem] {
        var output: [ClipboardItem] = []
        var protectedNames = Set(input.filter(\.isPinned).compactMap(\.imageFileName))
        for var item in input {
            guard item.kind == .image, let imageData = item.imagePNGData else {
                output.append(item)
                continue
            }
            let result = ClipboardImageStorage.store(
                imageData,
                at: imageDirectoryURL,
                protectedFileNames: protectedNames
            )
            guard let reference = result.reference else { continue }
            item.imagePNGData = nil
            item.imageFileName = reference.fileName
            item.imageContentHash = reference.contentHash
            item.imageByteCount = reference.byteCount
            if item.isPinned { protectedNames.insert(reference.fileName) }
            output.removeAll { existing in
                existing.imageFileName.map(result.evictedFileNames.contains) ?? false
            }
            output.append(item)
        }
        return output
    }

    private func persistLocked(_ items: [ClipboardItem], backupExisting: Bool) throws {
        let envelope = HistoryEnvelope(
            schemaVersion: HistoryEnvelope.currentSchemaVersion,
            savedAt: Date(),
            items: items
        )
        let data = try JSONEncoder().encode(envelope)
        if backupExisting, FileManager.default.fileExists(atPath: fileURL.path) {
            let temporaryBackup = backupURL.appendingPathExtension("tmp")
            try? FileManager.default.removeItem(at: temporaryBackup)
            try FileManager.default.copyItem(at: fileURL, to: temporaryBackup)
            try? FileManager.default.removeItem(at: backupURL)
            try FileManager.default.moveItem(at: temporaryBackup, to: backupURL)
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: backupURL.path)
        }
        try data.write(to: fileURL, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
    }

    private func quarantineCorruptPrimaryLocked() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let suffix = formatter.string(from: Date())
        let quarantineURL = directoryURL.appendingPathComponent(
            "history-corrupt-\(suffix).json"
        )
        do {
            try FileManager.default.moveItem(at: fileURL, to: quarantineURL)
            try? FileManager.default.setAttributes(
                [.posixPermissions: 0o600],
                ofItemAtPath: quarantineURL.path
            )
        } catch {
            Logger.storage.error("Unable to quarantine corrupt history: \(error.localizedDescription, privacy: .public)")
        }
        return suffix
    }

    private func quarantineImagesLocked(suffix: String) {
        guard FileManager.default.fileExists(atPath: imageDirectoryURL.path) else { return }
        let quarantineURL = directoryURL.appendingPathComponent(
            "Images-corrupt-\(suffix)",
            isDirectory: true
        )
        do {
            try FileManager.default.moveItem(at: imageDirectoryURL, to: quarantineURL)
            ClipboardImageStorage.prepareDirectory(at: imageDirectoryURL)
        } catch {
            Logger.storage.error("Unable to quarantine image history: \(error.localizedDescription, privacy: .public)")
        }
    }
}

private extension Logger {
    static let storage = Logger(subsystem: "com.codex.edgepasteboard", category: "storage")
}
