import Cocoa
import Foundation
import os

struct StreamFile {
    var hash: String
    var type: AppConstants.StreamType
    var title: String = "Unknown stream"
    var param: String {
        switch type {
        case AppConstants.StreamType.magnet:
            return "infohash"
        default:
            return "id"
        }
    }

    var streamURL: URL {
        AppConstants.Docker.baseURL
            .appendingPathComponent("/ace/getstream")
            .appendingQuery(param, hash)
    }

    var m3uData: String {
        "#EXTM3U\n#EXTINF:0, Ace Link - \(title)\n\(streamURL.absoluteString)"
    }

    func addToHistory() {
        let file = AppConfig.streamsDir.appendingPathComponent("\(title).m3u8")
        os_log("Writing data file to %{public}s to maintain history.", file.path)
        do {
            try m3uData.write(to: file, atomically: false, encoding: .utf8)
        } catch {
            os_log("Writing data file failed.")
        }
    }

    func getURLForBundleType(_ bundle: Bundle) -> URL {
        if param == "infohash" { return streamURL }
        if bundle.isBrowser {
            return AppConstants.Docker.baseURL.appendingPathComponent("/webui/player/\(hash)")
        }
        return URL(string: "http://127.0.0.1:\(AppConstants.Docker.proxyPort)/live")!
            .appendingQuery("id", hash)
    }
}
