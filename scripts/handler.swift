import AppKit

let app = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let probe = URL(string: "acestream://test")!

@MainActor
func isDefault() -> Bool {
    NSWorkspace.shared.urlForApplication(toOpen: probe)?.standardizedFileURL.path == app.standardizedFileURL.path
}

if !isDefault() {
    let failure: String? = await withCheckedContinuation { result in
        NSWorkspace.shared.setDefaultApplication(at: app, toOpenURLsWithScheme: "acestream") { error in
            result.resume(returning: error?.localizedDescription)
        }
    }
    if let failure { print("Could not change the acestream handler: \(failure)") }
    if !isDefault() { exit(1) }
}
