import Foundation
import os

class AceStreamEngine: Service {
    var accessToken: String?
    var playlist: String?
    var containerID: String?
    let token = UUID().uuidString

    override var defaultError: String { "Cannot run AceStream server." }

    override var checkEverySeconds: Double { 0.1 }

    override func run() {
        _ = Process.runCommand("docker", "rm", "-f", AppConstants.Docker.containerName)
        let process = Process.runCommand(
            "docker",
            "run",
            "--rm", "--pull=never", "--init",
            "--detach",
            "--publish=127.0.0.1:\(AppConstants.Docker.enginePort):\(AppConstants.Docker.enginePort)",
            "--publish=127.0.0.1:\(AppConstants.Docker.proxyPort):\(AppConstants.Docker.proxyPort)",
            "--name=\(AppConstants.Docker.containerName)",
            AppConstants.Docker.image,
            "--access-token=\(token)"
        )
        if process.terminationStatus != 0 || process.standardOutContents.isEmpty {
            os_log("Cannot get engine ID...")
            return
        }
        containerID = process.standardOutContents
    }

    override func check() {
        guard containerID != nil else { callbackInMainThread(AppError("Cannot start ARM64 engine. Check ports 6878 and 6888.")); return }
        let serverURL = AppConstants.Docker.baseURL
            .appendingPathComponent("/webui/app/\(token)/server")
        os_log("Checking Ace Stream readiness…")
        urlSession.dataTask(with: serverURL) { data, _, _ in
            if let data = data, let str = String(data: data, encoding: .utf8) {
                self.accessToken = str.matches(for: "\"access_token\": \"([^\"]{64})\"").first
                self.playlist = str.matches(for: "\"playlist_id\": \"([^\"]{7})\"").first
                if self.containerID != nil, self.accessToken != nil {
                    self.callbackInMainThread()
                    return
                }
            }
            self.scheduleCheck()
        }.resume()
    }
}
