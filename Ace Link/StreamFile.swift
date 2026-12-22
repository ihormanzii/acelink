import Foundation
import OSLog

struct StreamFile {
    let hash: String
    let type: AppConstants.StreamType

    var param: String {
        type == .magnet ? "infohash" : "id"
    }

    var streamURL: URL {
        AppConstants.Docker.baseURL
            .appending(path: "ace/getstream")
            .appending(queryItems: [URLQueryItem(name: param, value: hash)])
    }

    func addToHistory(title: String?) {
        let separators = CharacterSet(charactersIn: "/:").union(.newlines)
        let name = (title ?? "Ace Link").components(separatedBy: separators).joined(separator: "-")
        let label = "\(name.prefix(90)) [\(hash.prefix(7))]"
        let m3uData = "#EXTM3U\n#EXTINF:0, Ace Link - \(label)\n\(streamURL.absoluteString)"
        let file = AppConfig.streamsDir.appending(component: "\(label).m3u8", directoryHint: .notDirectory)
        do {
            try m3uData.write(to: file, atomically: true, encoding: .utf8)
        } catch {
            Logger().error("Could not write stream history: \(error.localizedDescription)")
        }
    }

    func playbackURL(for bundle: Bundle) -> URL {
        if type == .magnet { return streamURL }
        if bundle.isBrowser {
            return AppConstants.Docker.baseURL.appending(path: "webui/player/\(hash)")
        }
        return AppConstants.Docker.proxyURL.appending(path: "live")
            .appending(queryItems: [URLQueryItem(name: "id", value: hash)])
    }
}
