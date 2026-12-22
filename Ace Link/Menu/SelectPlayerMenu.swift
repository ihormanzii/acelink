import AppKit
import UniformTypeIdentifiers

final class SelectPlayerMenu: PartialMenu {
    init() {
        let item = NSMenuItem(title: "Change media player…", action: #selector(selectPlayer), keyEquivalent: "")
        super.init(.separator(), item)
        item.target = self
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
            if let player = Bundle.application(id: identifier) {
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
        dialog.directoryURL = URL.applicationDirectory
        dialog.showsHiddenFiles = false
        dialog.treatsFilePackagesAsDirectories = false

        guard dialog.runModal() == .OK, let url = dialog.url, let bundle = Bundle(url: url) else { return }
        setPlayer(bundle: bundle)
    }

    private func setPlayer(bundle: Bundle) {
        guard let id = bundle.bundleIdentifier, id != Bundle.main.bundleIdentifier else {
            NSAlert.error("Choose a media player such as VLC or IINA.")
            return
        }
        if !bundle.supportsMKV {
            let partial = bundle.isBrowser || bundle.supportsMovies
            let reason = partial ? "does not support all audio and video encodings" : "will likely not be able to play streams"
            NSAlert.warning(
                messageText: partial ? "Not all streams supported" : "No player capabilities detected",
                informativeText: "\(bundle.name) \(reason). Switch to VLC or IINA if you encounter issues playing streams using this app."
            )
        }
        AppConfig.playerBundleIdentifier = id
    }
}
