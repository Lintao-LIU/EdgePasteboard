import AppKit

enum EdgePosition: String, CaseIterable {
    case bottom
    case top
    case left
    case right

    var title: String {
        switch self {
        case .bottom: L10n.text("position.bottom")
        case .top: L10n.text("position.top")
        case .left: L10n.text("position.left")
        case .right: L10n.text("position.right")
        }
    }

    var isHorizontal: Bool { self == .bottom || self == .top }
}

@MainActor
final class ClipboardPanel: NSPanel {
    static let interactiveStyleMask: NSWindow.StyleMask = [.borderless]

    var onResignKey: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func resignKey() {
        super.resignKey()
        guard isVisible else { return }
        onResignKey?()
    }
}

@MainActor
enum GlassContainerFactory {
    static func make(contentView: NSView) -> NSView {
        if #available(macOS 26.0, *) {
            let container = NSGlassEffectContainerView(frame: .zero)
            container.translatesAutoresizingMaskIntoConstraints = false
            container.spacing = 0

            let glassView = NSGlassEffectView(frame: .zero)
            glassView.translatesAutoresizingMaskIntoConstraints = false
            glassView.contentView = contentView
            glassView.cornerRadius = 18
            glassView.style = .clear
            if NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency {
                glassView.style = .regular
                glassView.tintColor = NSColor.windowBackgroundColor.withAlphaComponent(0.88)
            }
            container.contentView = glassView
            return wrap(container)
        }

        let materialView = NSVisualEffectView(frame: .zero)
        prepareFallbackHost(materialView)
        materialView.material = .popover
        materialView.blendingMode = .behindWindow
        materialView.state = .active
        if NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency {
            materialView.material = .windowBackground
            materialView.blendingMode = .withinWindow
        }
        attach(contentView, to: materialView)
        return wrap(materialView)
    }

    private static func prepareFallbackHost(_ host: NSView) {
        host.translatesAutoresizingMaskIntoConstraints = false
        host.wantsLayer = true
        host.layer?.cornerRadius = 18
        host.layer?.cornerCurve = .continuous
        host.layer?.masksToBounds = true
        host.layer?.borderWidth = 0
    }

    private static func wrap(_ roundedHost: NSView) -> NSView {
        let wrapper = NSView(frame: .zero)
        wrapper.translatesAutoresizingMaskIntoConstraints = true
        wrapper.autoresizingMask = [.width, .height]
        wrapper.wantsLayer = true
        wrapper.layer?.backgroundColor = NSColor.clear.cgColor
        wrapper.addSubview(roundedHost)
        NSLayoutConstraint.activate([
            roundedHost.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor, constant: 1),
            roundedHost.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor, constant: -1),
            roundedHost.topAnchor.constraint(equalTo: wrapper.topAnchor, constant: 1),
            roundedHost.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor, constant: -1)
        ])
        return wrapper
    }

    private static func attach(_ contentView: NSView, to host: NSView) {
        contentView.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(contentView)
        NSLayoutConstraint.activate([
            contentView.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            contentView.topAnchor.constraint(equalTo: host.topAnchor),
            contentView.bottomAnchor.constraint(equalTo: host.bottomAnchor)
        ])
    }
}
