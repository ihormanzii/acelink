import AppKit

final class InstallDockerMenu: PartialMenu {
    private let downloadURL = URL(string: "https://www.docker.com/products/docker-desktop/")!

    init() {
        let status = NSMenuItem(title: "Docker is required to play streams", action: nil, keyEquivalent: "")
        let install = NSMenuItem(title: "Download Docker…", action: #selector(install(_:)), keyEquivalent: "")
        super.init(status, install, .separator())
        status.isEnabled = false
        install.target = self
    }

    override func update(canPlay: Bool) {
        for item in items {
            item.isHidden = canPlay
        }
    }

    @objc
    private func install(_: NSMenuItem?) {
        NSWorkspace.shared.open(downloadURL)
    }
}
