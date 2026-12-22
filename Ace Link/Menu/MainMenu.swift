import Cocoa
import SwiftUI

@MainActor
final class MainMenu: NSObject, NSMenuDelegate {
    let menu: NSMenu
    private let settings = SettingsWindow()
    private let player = SelectPlayerMenu()
    private let statistics = StatisticsModel()
    private let statisticsItem = NSMenuItem()
    private let statisticsSeparator = NSMenuItem.separator()
    private lazy var partialMenus: [PartialMenu] = [
        InstallDockerMenu(),
        OpenStreamMenu(),
        HistoryMenu(),
        player
    ]

    let openHelpDialogItem = NSMenuItem(
        title: "Help on opening streams…",
        action: #selector(openHelpDialog(_:)),
        keyEquivalent: ""
    )

    let quitItem = NSMenuItem(
        title: "Quit Ace Link",
        action: #selector(NSApplication.shared.terminate(_:)),
        keyEquivalent: "q"
    )

    init(title: String) {
        menu = NSMenu(title: title)
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false
        openHelpDialogItem.target = self

        let statsView = NSHostingView(rootView: StatisticsView(model: statistics))
        statsView.frame.size = statsView.fittingSize
        statisticsItem.view = statsView
        menu.addItem(statisticsItem)
        menu.addItem(statisticsSeparator)

        for partialMenu in partialMenus {
            for item in partialMenu.items {
                menu.addItem(item)
            }
        }

        let preferences = NSMenuItem(title: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
        preferences.target = self
        menu.addItem(preferences)
        menu.addItem(openHelpDialogItem)
        menu.addItem(quitItem)

        menuNeedsUpdate(menu)
    }

    @objc private func showSettings() {
        settings.show { [player] in player.selectPlayer(nil) }
    }

    func menuWillOpen(_ menu: NSMenu) {
        if Preferences.statsEnabled { statistics.start() }
    }

    func menuDidClose(_ menu: NSMenu) {
        statistics.stop()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        statisticsItem.isHidden = !Preferences.statsEnabled
        statisticsSeparator.isHidden = statisticsItem.isHidden
        let canPlay = Process.runCommand("docker", "--version").terminationStatus == 0
        for menu in partialMenus {
            menu.update(canPlay: canPlay)
        }
    }

    @objc
    func openHelpDialog(_: NSMenuItem?) {
        let alert = NSAlert()
        alert.messageText = "How to open a stream using Ace Link?"
        alert.informativeText = """
        The Open stream option is enabled when a supported format is detected on your clipboard.

        Supported formats:

        • AceStream hash.
        Example: 049ea83561b6213dee5ae806cfdf52838a4c921e

        • AceStream hash including protocol.
        Example: acestream://049ea83561b6213dee5ae806cfdf52838a4c921e

        • Magnet URI starting with magnet:?x followed by parameters.
        Example: magnet:?xt=urn:btih:c12fe1c06bbe254a9dc9f519b335aa7c1367a88a

        You can also open streams by selecting Ace Link when opening acestream:// or magnet: links.
        """
        alert.accessoryView = NSView(frame: NSRect(x: 0, y: 0, width: 500, height: 0))
        alert.alertStyle = .informational
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}
