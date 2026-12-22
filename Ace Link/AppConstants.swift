import Foundation

public enum AppConstants {
    static var version: String {
        if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String, !version.isEmpty {
            return version
        }
        if let url = Bundle.main.url(forResource: "VERSION", withExtension: nil),
           let text = try? String(contentsOf: url, encoding: .utf8) {
            return text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return "0.0.0"
    }

    enum Scheme: String, CaseIterable {
        case magnet
        case acestream
    }

    enum StreamType {
        case acestream
        case magnet
    }

    enum Docker {
        static let baseURL = URL(string: "http://127.0.0.1:\(enginePort)")!
        static let bundleID = "com.docker.docker"
        static let containerName = "acelink-arm64-v2"
        static let enginePort = 6878
        static let repository = "ihormanzii/acelink-arm64"
        static let image = "\(repository):\(AppConstants.version)"
        static let proxyPort = 6888
        static let proxyURL = URL(string: "http://127.0.0.1:\(proxyPort)")!
    }
}
