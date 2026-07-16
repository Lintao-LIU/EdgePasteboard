import AppKit
import Foundation

enum ClipboardSelfCheck {
    @MainActor
    static func run() -> Bool {
        let pasteboard = NSPasteboard(
            name: NSPasteboard.Name("EdgePasteboardSelfCheck.\(UUID().uuidString)")
        )
        defer { pasteboard.releaseGlobally() }

        let monitor = ClipboardMonitor(pasteboard: pasteboard)
        let expected = "可以从历史记录粘贴"
        let item = ClipboardItem(
            id: UUID(),
            kind: .text,
            title: "回归检查",
            content: expected,
            sourceApplication: "Self Check",
            sourceBundleIdentifier: nil,
            createdAt: Date(),
            imagePNGData: nil,
            filePath: nil,
            isPinned: false
        )

        monitor.restore(item, plainText: false) {}
        let actual = pasteboard.string(forType: .string)
        if actual == expected {
            FileHandle.standardOutput.write(Data("clipboard-restore-check=passed\n".utf8))
            return true
        }
        FileHandle.standardError.write(Data("clipboard-restore-check=failed\n".utf8))
        return false
    }
}
