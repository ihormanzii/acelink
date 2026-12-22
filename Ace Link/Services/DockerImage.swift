import Foundation

enum DockerImage {
    @MainActor
    static func ensureAvailable(onBuild: () -> Void) async throws {
        if await isAvailable() { return }
        guard let context = Bundle.main.resourceURL?.appendingPathComponent("Docker"),
              FileManager.default.fileExists(atPath: context.appendingPathComponent("Dockerfile").path) else {
            throw AppError("Docker build files are missing. Reinstall Ace Link.")
        }
        onBuild()
        let result = await Process.runAsync("docker", "build", "--platform", "linux/arm64", "--load",
                                            "--progress=plain", "--tag", AppConstants.Docker.image, context.path)
        guard result.terminationStatus == 0, await isAvailable() else {
            throw AppError("Docker could not build the ARM64 image. Check your connection and disk space, then reopen the stream.\n\n\(result.standardOutContents.suffix(500))")
        }
    }

    private static func isAvailable() async -> Bool {
        let result = await Process.runAsync("docker", "image", "inspect", "--format",
                                            "{{.Os}}/{{.Architecture}}", AppConstants.Docker.image)
        return result.terminationStatus == 0 && result.standardOutContents == "linux/arm64"
    }
}
