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
        case none
    }

    enum Docker {
        static let baseURL = URL(string: "http://127.0.0.1:\(enginePort)")!
        static let bundleID = "com.docker.docker"
        static let containerName = "acelink-arm64-v2"
        static let enginePort = 6878
        static let archive = Bundle.main.url(forResource: "acelink-arm64", withExtension: "tar.gz")
        static let image = "ihormanzii/acelink-arm64:\(AppConstants.version)"
        static let proxyPort = 6888
    }
}
