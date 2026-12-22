import AppKit

@main
struct MenuCheck {
    @MainActor
    static func main() throws {
        let button = NSButton(frame: NSRect(x: 0, y: 0, width: 24, height: 24))
        let spinner = LoadingIndicator()
        spinner.attach(to: button)
        spinner.startAnimation(nil)
        precondition(spinner.style == .spinning && spinner.hitTest(.zero) == nil)
        spinner.stopAnimation(nil)
        precondition(!spinner.isDisplayedWhenStopped)
        print("PASS native indicator and menu click handling")

        let docker = InstallDockerMenu()
        let items = docker.items
        precondition(items.last?.isSeparatorItem == true)
        for installed in [true, false, true] {
            docker.update(canPlay: installed)
            precondition(items.allSatisfy { $0.isHidden == installed })
        }

        let app = URL(filePath: CommandLine.arguments[1]).appending(path: "Player.app")
        let contents = app.appending(path: "Contents")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        let types: [[String: Any]] = [
            ["CFBundleTypeExtensions": ["mov", "MKV"]],
            ["LSItemContentTypes": ["PUBLIC.MOVIE"]],
            ["CFBundleTypeRole": "Editor", "CFBundleTypeName": "HTML Document"]
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: ["CFBundleDocumentTypes": types],
                                                       format: .xml, options: 0)
        try data.write(to: contents.appending(path: "Info.plist"))
        let player = Bundle(url: app)!
        precondition(player.name == "Player" && player.supportsMKV && player.supportsMovies && !player.isBrowser)
        print("PASS Docker menu visibility and player capabilities")
    }
}
