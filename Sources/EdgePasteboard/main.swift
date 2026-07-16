import AppKit
import Darwin

if ProcessInfo.processInfo.environment["EDGE_PASTEBOARD_SELF_TEST"] == "1" {
    Darwin.exit(ClipboardSelfCheck.run() ? EXIT_SUCCESS : EXIT_FAILURE)
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.run()
