import Cocoa
import os

public enum AppConfig: String {
    case bundleIdentifier

    static var streamsDir: URL {
        URL.applicationSupportDirectory.appending(path: "Ace Link/streams", directoryHint: .isDirectory)
    }

    static var playerBundleIdentifier: String? {
        get {
            UserDefaults.standard.string(forKey: bundleIdentifier.rawValue)
        }
        set(value) {
            UserDefaults.standard.set(value, forKey: bundleIdentifier.rawValue)
        }
    }

    static var playerBundle: Bundle? {
        guard let playerBundleIdentifier = playerBundleIdentifier else {
            os_log("No player selected")
            return nil
        }
        guard let bundle = NSWorkspace.shared.getBundle(bundleID: playerBundleIdentifier) else {
            os_log("No such bundle %{public}@", playerBundleIdentifier)
            return nil
        }
        return bundle
    }
}
