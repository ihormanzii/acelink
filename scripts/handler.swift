import AppKit

let app = URL(filePath: CommandLine.arguments[1], directoryHint: .isDirectory)
let probe = URL(string: "acestream://test")!

@MainActor
func isDefault() -> Bool {
    NSWorkspace.shared.urlForApplication(toOpen: probe)?.standardizedFileURL == app.standardizedFileURL
}

@MainActor
func registerHandler() async {
    guard !isDefault() else { return }
    do {
        try await NSWorkspace.shared.setDefaultApplication(at: app, toOpenURLsWithScheme: "acestream")
    } catch {
        print("Could not change the acestream handler: \(error.localizedDescription)")
    }
    if !isDefault() { exit(1) }
}

await registerHandler()
