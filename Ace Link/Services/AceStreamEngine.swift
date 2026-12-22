import Foundation

struct AceStreamEngine {
    private let containerID: String
    let accessToken: String

    @MainActor
    static func prepare(reusing engine: Self?, onBuild: () -> Void) async throws -> Self? {
        if let engine, await engine.isRunning() { return engine }
        try await DockerEngine.ensureRunning()
        try await DockerImage.ensureAvailable(onBuild: onBuild)
        return nil
    }

    static func start(bufferSeconds: Int) async throws -> Self {
        let docker = AppConstants.Docker.self
        let token = UUID().uuidString
        _ = await Process.runAsync("docker", "rm", "-f", docker.containerName)
        let result = await Process.runAsync(
            "docker", "run", "--rm", "--pull=never", "--init", "--detach",
            "--publish=127.0.0.1:\(docker.enginePort):\(docker.enginePort)",
            "--publish=127.0.0.1:\(docker.proxyPort):\(docker.proxyPort)",
            "--name=\(docker.containerName)", docker.image, "--access-token=\(token)",
            "--live-buffer-time=\(bufferSeconds)"
        )
        let id = result.standardOutContents
        guard result.terminationStatus == 0, !id.isEmpty else {
            throw AppError("Cannot start ARM64 engine. Check ports \(docker.enginePort) and \(docker.proxyPort).")
        }
        let url = docker.baseURL.appending(path: "webui/app/\(token)/server")
        do {
            let accessToken: String = try await waitFor(timeout: .seconds(30), interval: .milliseconds(100), error: "Ace Stream did not become ready.") {
                guard let data = await engineData(url) else { return nil }
                let page = String(decoding: data, as: UTF8.self)
                return page.firstMatch(of: /"access_token"\s*:\s*"([^"]{64})"/).map { String($0.1) }
            }
            return Self(containerID: id, accessToken: accessToken)
        } catch {
            await kill(id)
            throw error
        }
    }

    private static func kill(_ id: String) async {
        _ = await Process.runAsync("docker", "kill", id)
    }

    func stop(terminating: Bool = false) {
        if terminating {
            // macOS can exit before an asynchronous shutdown finishes.
            _ = Process.runCommand("docker", "kill", containerID)
        } else {
            Task { await Self.kill(containerID) }
        }
    }

    private func isRunning() async -> Bool {
        let url = AppConstants.Docker.baseURL.appending(path: "webui/api/service")
            .appending(queryItems: [URLQueryItem(name: "method", value: "get_version")])
        return await engineData(url, timeout: 1) != nil
    }
}

private let engineSession = URLSession(configuration: .ephemeral)

func engineResponse(_ url: URL, timeout: TimeInterval) async -> (data: Data, status: Int)? {
    let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
    guard let (data, response) = try? await engineSession.data(for: request),
          let http = response as? HTTPURLResponse else { return nil }
    return (data, http.statusCode)
}

func engineData(_ url: URL, timeout: TimeInterval = 3) async -> Data? {
    guard let response = await engineResponse(url, timeout: timeout), response.status == 200 else { return nil }
    return response.data
}
