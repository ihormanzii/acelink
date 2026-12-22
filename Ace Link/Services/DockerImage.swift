import Foundation

class DockerImage: Service {
    var onBuild: (() -> Void)?
    private var failure: String?

    override var defaultError: String {
        failure ?? "Check Docker Desktop, your internet connection and available disk space, then reopen the stream to retry."
    }

    override func run() {
        guard let context = Bundle.main.resourceURL?.appendingPathComponent("Docker"),
              FileManager.default.fileExists(atPath: context.appendingPathComponent("Dockerfile").path) else {
            failure = "The Docker build files are missing. Reinstall Ace Link from the DMG."
            return
        }
        if let notify = onBuild { DispatchQueue.main.async { notify() } }
        let result = Process.runCommand("docker", "build", "--platform", "linux/arm64", "--load",
                                        "--progress=plain", "--tag", AppConstants.Docker.image, context.path)
        if result.terminationStatus != 0 {
            let details = result.standardOutContents.suffix(500)
            failure = "Docker could not build the ARM64 image. Check your connection and reopen the stream to retry.\n\n\(details)"
        }
    }

    override func hasRunSuccesfully() -> Bool {
        let result = Process.runCommand("docker", "image", "inspect", "--format",
                                        "{{.Os}}/{{.Architecture}}", AppConstants.Docker.image)
        return result.terminationStatus == 0 && result.standardOutContents == "linux/arm64"
    }

    override func check() {
        callbackInMainThread(failure == nil && hasRunSuccesfully() ? nil : AppError(defaultError))
    }
}
