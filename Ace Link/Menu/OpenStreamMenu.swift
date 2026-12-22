import AppKit

final class OpenStreamMenu: PartialMenu {
    private let openStreamItem = NSMenuItem(
        title: "Open stream from clipboard",
        action: #selector(openStreamFromClipboard(_:)),
        keyEquivalent: "v"
    )

    init() {
        super.init(openStreamItem)
        openStreamItem.target = self
    }

    private var streamFromClipboard: StreamFile? {
        NSPasteboard.general.string(forType: .string).flatMap(ExtractStream.from(unverifiedData:))
    }

    @objc
    private func openStreamFromClipboard(_: NSMenuItem?) {
        if let stream = streamFromClipboard {
            appDelegate.openStream(stream)
        }
    }

    override func update(canPlay: Bool) {
        openStreamItem.isEnabled = canPlay && streamFromClipboard != nil
        if let playerBundle = AppConfig.playerBundle {
            openStreamItem.image = NSWorkspace.shared.icon(forFile: playerBundle.bundleURL.path(percentEncoded: false))
            openStreamItem.image?.size = NSSize(width: 24.0, height: 24.0)
        }
    }
}
