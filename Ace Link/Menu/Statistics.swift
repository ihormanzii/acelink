import SwiftUI

struct StreamStatistics: Decodable, Sendable {
    let speed_down: Double?
    let speed_up: Double?
    let peers: Int?
    let memory_bytes: Int64?

    static func fetch() async -> Self? {
        let url = AppConstants.Docker.proxyURL.appendingPathComponent("stats")
        guard let data = await engineData(url, timeout: 2) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }
}

@MainActor
@Observable final class StatisticsModel {
    var snapshot: StreamStatistics?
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
            metric("Download", "arrow.down.circle", rate(stats?.speed_down))
            metric("Upload", "arrow.up.circle", rate(stats?.speed_up))
            metric("Peers", "person.2", stats?.peers.map(String.init) ?? "—")
            metric("Container memory", "memorychip", stats?.memory_bytes.map { "\($0 / 1_048_576) MiB" } ?? "—")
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
