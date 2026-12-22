import Foundation

enum AppConfig {
    static let playerKey = "bundleIdentifier"
    static let bufferRange = 2...30
    static let defaultStats = true
    static let liveBuffer = "liveBufferSeconds"
    static let idleTimeout = "idleTimeoutSeconds"
    static let showStats = "showStreamStatistics"
    static let defaultBuffer = 6
    static let defaultIdle = 90

    static var buffer: Int {
        let value = UserDefaults.standard.integer(forKey: liveBuffer)
        return bufferRange.contains(value) ? value : defaultBuffer
    }

    static var idleSeconds: Int {
        UserDefaults.standard.object(forKey: idleTimeout) as? Int ?? defaultIdle
    }

    static var statsEnabled: Bool {
        UserDefaults.standard.object(forKey: showStats) as? Bool ?? defaultStats
    }

    static let streamsDir = URL.applicationSupportDirectory.appending(path: "Ace Link/streams", directoryHint: .isDirectory)

    static var playerBundleIdentifier: String? {
        get { UserDefaults.standard.string(forKey: playerKey) }
        set { UserDefaults.standard.set(newValue, forKey: playerKey) }
    }

    static var playerBundle: Bundle? {
        playerBundleIdentifier.flatMap(Bundle.application(id:))
    }
}
