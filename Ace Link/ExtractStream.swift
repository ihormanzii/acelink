import Foundation

enum ExtractStream {
    static func from(applicationURL url: URL) -> StreamFile? {
        switch url.scheme?.lowercased() {
        case "acestream":
            guard url.user == nil, url.password == nil, url.port == nil,
                  url.path().isEmpty || url.path() == "/" else { return nil }
            return stream(url.host(), .acestream)
        case "magnet":
            let topics = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            for item in topics where item.name == "xt" {
                if let value = item.value, value.lowercased().hasPrefix("urn:btih:"),
                   let result = stream(String(value.dropFirst("urn:btih:".count)), .magnet) {
                    return result
                }
            }
            return nil
        default:
            return nil
        }
    }

    static func from(unverifiedData: String) -> StreamFile? {
        let value = unverifiedData.trimmingCharacters(in: .whitespacesAndNewlines)
        if let hash = stream(value, .acestream) { return hash }
        guard value.contains(":"), let url = URL(string: value) else { return nil }
        return from(applicationURL: url)
    }

    static func from(historyURL: URL) -> StreamFile? {
        let items = URLComponents(url: historyURL, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return stream(items.first { $0.name == "id" }?.value, .acestream)
            ?? stream(items.first { $0.name == "infohash" }?.value, .magnet)
    }

    private static func stream(_ hash: String?, _ type: AppConstants.StreamType) -> StreamFile? {
        guard let hash, hash.wholeMatch(of: /[a-fA-F0-9]{40}/) != nil else { return nil }
        return StreamFile(hash: hash, type: type)
    }
}
