import Cocoa
import os

class HistoryMenu: PartialMenu {
    private var menuItem = NSMenuItem(title: "History", action: nil, keyEquivalent: "")

    override public var items: [NSMenuItem] {
        [NSMenuItem.separator(), menuItem]
    }

    override func update(canPlay: Bool) {
        setSubmenuItems(canPlay: canPlay)
    }

    private func getHistory() -> [URL] {
        do {
            let directory = AppConfig.streamsDir
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let files = try FileManager.default.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: [.contentModificationDateKey], options: .skipsHiddenFiles
            )
            return files.filter { $0.pathExtension == "m3u8" }
                .map { file in
                    let date = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
                    return (file, date ?? .distantPast)
                }
                .sorted { $0.1 > $1.1 }
                .map { $0.0 }
        } catch {
            os_log("Unable to read stream history: %@", error.localizedDescription)
            return []
        }
    }

    private func setSubmenuItems(canPlay: Bool) {
        let files = getHistory()
        let menu = NSMenu()
        menuItem.submenu = menu
        menuItem.isEnabled = !files.isEmpty

        if !files.isEmpty {
            let item = NSMenuItem(
                title: "Manage history…",
                action: #selector(openInFinder(_:)),
                keyEquivalent: "H"
            )
            item.target = self
            item.isEnabled = canPlay
            menu.addItem(item)
        }

        for file in files {
            let item = NSMenuItem(
                title: file.deletingPathExtension().lastPathComponent,
                action: #selector(openHistoryFile(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = file
            menu.addItem(item)
        }
    }

    @objc
    private func openInFinder(_: NSMenuItem?) {
        NSWorkspace.shared.open(AppConfig.streamsDir)
    }

    @objc
    private func openHistoryFile(_ sender: NSMenuItem?) {
        guard let file = sender?.representedObject as? URL else {
            return
        }
        do {
            let fileContents = try String(contentsOf: file, encoding: .utf8)
            openAsStream(fileContents: fileContents)
        } catch {
            os_log("Could not open history file: %@", error.localizedDescription)
        }
    }

    private func openAsStream(fileContents: String) {
        let playlistLines = fileContents.components(separatedBy: CharacterSet.newlines)
        for line in playlistLines where line.hasPrefix("http://") {
            if let historyURL = URL(string: line) {
                if let file = ExtractStream.from(historyURL: historyURL) {
                    appDelegate.openStream(file)
                }
            }
        }
    }
}
