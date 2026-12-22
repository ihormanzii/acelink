import AppKit

@main
struct MenuCheck {
    @MainActor
    static func main() throws {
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
