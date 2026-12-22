import SwiftUI

struct StreamStatistics: Decodable, Sendable {
    let speedDown: Double?
    let speedUp: Double?
    let peers: Int?
    let memoryBytes: Int64?

    static func fetch() async -> Self? {
        let url = AppConstants.Docker.proxyURL.appending(path: "stats")
        guard let data = await engineData(url, timeout: 2) else { return nil }
        return decode(data)
    }

    static func decode(_ data: Data) -> Self? {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try? decoder.decode(Self.self, from: data)
    }
}

@MainActor
@Observable final class StatisticsModel {
    private(set) var snapshot: StreamStatistics?
    private var polling: Task<Void, Never>?

    func start() {
        stop()
        polling = Task { [weak self] in
            while !Task.isCancelled {
                let result = await StreamStatistics.fetch()
                guard !Task.isCancelled else { return }
                self?.snapshot = result
                do { try await Task.sleep(for: .seconds(2)) } catch { return }
            }
        }
    }

    func stop() {
        polling?.cancel()
        polling = nil
        snapshot = nil
    }
}

struct StatisticsView: View {
    let model: StatisticsModel
    private func rate(_ speed: Double?) -> String {
        guard let speed else { return "—" }
        return speed.formatted(.number.precision(.fractionLength(0))) + " kB/s"
    }

    var body: some View {
        let stats = model.snapshot
        VStack(spacing: 5) {
            metric("Download", "arrow.down.circle", rate(stats?.speedDown))
            metric("Upload", "arrow.up.circle", rate(stats?.speedUp))
            metric("Peers", "person.2", stats?.peers.map(String.init) ?? "—")
            metric("Container memory", "memorychip", stats?.memoryBytes.map { "\($0 / 1_048_576) MiB" } ?? "—")
        }
        .padding(.horizontal, 14)
        .frame(width: 266, height: 96)
    }

    private func metric(_ name: String, _ icon: String, _ value: String) -> some View {
        HStack {
            Image(systemName: icon).frame(width: 18).foregroundStyle(.secondary)
            Text(name)
            Spacer()
            Text(value).monospacedDigit().fontWeight(.medium)
        }.font(.system(size: 13))
    }
}
