import Foundation

enum DockerEngine {
    static func ensureRunning() async throws {
        if await isRunning() { return }
        _ = await Process.runAsync("open", "-b", AppConstants.Docker.bundleID, "--hide", "--background")
        let _: Void = try await waitFor(timeout: .seconds(180), interval: .seconds(2), error: "Cannot start Docker Desktop.") {
            await isRunning() ? () : nil
        }
    }

    private static func isRunning() async -> Bool {
        await Process.runAsync("docker", "version", "--format", "{{.Server.Version}}").terminationStatus == 0
    }
}
