import Foundation

class DockerImage: Service {
    override var defaultError: String {
        if AppConstants.Docker.archive != nil {
            return "Could not import the bundled ARM64 image. Check Docker Desktop and free disk space, then reopen the stream."
        }
        return "Run make docker in the Ace Link source directory."
    }

    override func run() {
        guard let archive = AppConstants.Docker.archive else { return }
        _ = Process.runCommand("docker", "load", "--quiet", "--input", archive.path)
    }

    override func hasRunSuccesfully() -> Bool {
        let process = Process.runCommand(
            "docker", "image", "inspect", "--format", "{{.Os}}/{{.Architecture}}", AppConstants.Docker.image
        )
        return process.terminationStatus == 0 &&
            process.standardOutContents.trimmingCharacters(in: .whitespacesAndNewlines) == "linux/arm64"
    }

    override func check() {
        callbackInMainThread(hasRunSuccesfully() ? nil : AppError(defaultError))
    }
}
