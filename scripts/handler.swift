import AppKit

let workspace = NSWorkspace.shared
let app = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let probe = URL(string: "acestream://test")!
func isDefault() -> Bool {
    workspace.urlForApplication(toOpen: probe)?.standardizedFileURL.path == app.standardizedFileURL.path
}

if !isDefault() {
    workspace.setDefaultApplication(at: app, toOpenURLsWithScheme: "acestream") { error in
        if let error = error {
            print("Could not change the acestream handler: \(error.localizedDescription)")
        }
        exit(isDefault() ? 0 : 1)
    }
    RunLoop.main.run()
}
