import Foundation

private struct PlaylistResponse: Decodable {
    struct Result: Decodable { let playlist: [Item] }
    struct Item: Decodable { let title: String }
    let result: Result
}

extension AceStreamEngine {
    private func playlistURL(_ method: String) -> URL {
        AppConstants.Docker.baseURL.appendingPathComponent("server/api")
            .appending(queryItems: [
                URLQueryItem(name: "method", value: method),
                URLQueryItem(name: "token", value: accessToken)
            ])
    }

    func title(for stream: StreamFile) async -> String? {
        let add = playlistURL("playlist_add_item").appending(queryItems: [URLQueryItem(name: stream.param, value: stream.hash)])
        guard await engineData(add) != nil else { return nil }
        let list = playlistURL("playlist_get")
        return try? await waitFor(timeout: .seconds(8), interval: .milliseconds(500), error: "Cannot get stream title.") {
            guard let data = await engineData(list) else { return nil }
            let response = try? JSONDecoder().decode(PlaylistResponse.self, from: data)
            return response?.result.playlist.last?.title
        }
    }
}
