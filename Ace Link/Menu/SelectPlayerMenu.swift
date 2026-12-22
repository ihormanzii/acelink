import Cocoa
import UniformTypeIdentifiers
import os

class SelectPlayerMenu: PartialMenu {
    private let selectPlayerMenuItem = NSMenuItem(
        title: "Change media player…",
        action: #selector(selectPlayer),
        keyEquivalent: ""
    )

    override public var items: [NSMenuItem] {
        [NSMenuItem.separator(), selectPlayerMenuItem]
    }

    override init() {
        super.init()
        selectPlayerMenuItem.target = self
        if AppConfig.playerBundleIdentifier == nil {
            setDefaultPlayer()
        }
    }

    private func setDefaultPlayer() {
        let playerBundleIdentifiers = [
            "org.videolan.vlc",
            "com.colliderli.iina",
            "io.mpv",
            "com.apple.QuickTimePlayerX",
            "com.apple.Safari"
        ]
        for identifier in playerBundleIdentifiers {
            if let player = NSWorkspace.shared.getBundle(bundleID: identifier) {
                setPlayer(bundle: player)
                return
            }
        }
    }

    @objc
    func selectPlayer(_: NSMenuItem?) {
        let dialog = NSOpenPanel()

        dialog.message = "Select a media player"
        dialog.allowedContentTypes = [.applicationBundle]
        dialog.allowsMultipleSelection = false
        dialog.canChooseDirectories = false
        dialog.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        dialog.showsHiddenFiles = false
        dialog.treatsFilePackagesAsDirectories = false

        if dialog.runModal() == NSApplication.ModalResponse.OK {
            if let url = dialog.url, let bundle = Bundle(url: url) {
                os_log("Selected app %{public}@", bundle.name)
                setPlayer(bundle: bundle)
            }
        }
    }

    func setPlayer(bundle: Bundle) {
        guard let id = bundle.bundleIdentifier, id != Bundle.main.bundleIdentifier else {
            NSAlert.error("Choose a media player such as VLC or IINA.")
            return
        }
        warnCapabilities(bundle: bundle)
        AppConfig.playerBundleIdentifier = id
    }

    private func warnCapabilities(bundle: Bundle) {
        if bundle.supports(fileExtension: "mkv") {
            // Players that support mkv will likely play anything you throw at it.
            // Typically we need h264, ac3, adts and ts support, however streams could use any
            // codec.
            // Browsers are unable to play the adts audio codec, which is relatively popular in
            // streams.
            return
        }

        let recommendSentence = "Switch to VLC or IINA if you encounter " +
            "issues playing streams using this app."

        if bundle.isBrowser || bundle.supports(typeConformsTo: "public.movie") {
            NSAlert.warning(
                messageText: "Not all streams supported",
                informativeText: "\(bundle.name) does not support all audio and video encodings. " +
                    recommendSentence
            )
        } else {
            NSAlert.warning(
                messageText: "No player capabilities detected",
                informativeText: "\(bundle.name) will likely not be able to play streams. " +
                    recommendSentence
            )
        }
    }
}
