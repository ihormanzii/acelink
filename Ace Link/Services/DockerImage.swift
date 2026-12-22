import Foundation

class DockerImage: Service {
    override var defaultError: String {
        "Load the ARM64 image with docker load or run make docker in the Ace Link source directory."
    }

    override func hasRunSuccesfully() -> Bool {
        let process = Process.runCommand(
            "docker", "image", "inspect", "--format", "{{.Os}}/{{.Architecture}}", AppConstants.Docker.image
        )
        return process.terminationStatus == 0 &&
            process.standardOutContents.trimmingCharacters(in: .whitespacesAndNewlines) == "linux/arm64"
    }

    override func check() {
        callbackInMainThread(AppError(defaultError))
    }
}
