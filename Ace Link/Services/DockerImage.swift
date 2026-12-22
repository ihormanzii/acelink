import Foundation

enum DockerImage {
    @MainActor private static var checkedOldImages = false

    @MainActor
    static func ensureAvailable(onBuild: () -> Void) async throws {
        if !(await isAvailable()) {
            try await build(onBuild: onBuild)
        }
        // Only prune after verifying the requested image, never on a failed upgrade.
        guard !checkedOldImages else { return }
        checkedOldImages = true
        await removeOldVersions()
    }

    @MainActor
    private static func build(onBuild: () -> Void) async throws {
        guard let context = Bundle.main.resourceURL?.appending(path: "Docker", directoryHint: .isDirectory),
              (try? context.appending(path: "Dockerfile").checkResourceIsReachable()) == true else {
            throw AppError("Docker build files are missing. Reinstall Ace Link.")
        }
        onBuild()
        let result = await Process.runAsync("docker", "build", "--platform", "linux/arm64", "--load",
                                            "--progress=plain", "--tag", AppConstants.Docker.image, context.path(percentEncoded: false))
        guard result.terminationStatus == 0, await isAvailable() else {
            throw AppError("Docker could not build the ARM64 image. Check your connection and disk space, then reopen the stream.\n\n\(result.standardOutContents.suffix(500))")
        }
    }

    private static func isAvailable(_ image: String = AppConstants.Docker.image) async -> Bool {
        let result = await Process.runAsync("docker", "image", "inspect", "--format",
                                            "{{.Os}}/{{.Architecture}}", image)
        return result.terminationStatus == 0 && result.standardOutContents == "linux/arm64"
    }

    private static func versionParts(_ tag: String) -> [Int]? {
        let parts = tag.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3 else { return nil }
        let numbers = parts.compactMap { Int($0) }
        guard numbers.count == 3, numbers.allSatisfy({ $0 >= 0 }),
              numbers.map(String.init).joined(separator: ".") == tag else { return nil }
        return numbers
    }

    private static func removeOldVersions() async {
        let repo = AppConstants.Docker.repository
        guard let current = versionParts(AppConstants.version) else { return }
        let images = await Process.runAsync("docker", "image", "ls", "--format", "{{.Repository}}:{{.Tag}}", repo)
        guard images.terminationStatus == 0 else { return }

        let older = images.standardOutContents.split(separator: "\n").compactMap { line -> [Int]? in
            guard line.hasPrefix(repo + ":"), let parts = versionParts(String(line.dropFirst(repo.count + 1))),
                  parts.lexicographicallyPrecedes(current) else { return nil }
            return parts
        }.sorted { $1.lexicographicallyPrecedes($0) }

        var keptRollback = false
        for version in older {
            let image = repo + ":" + version.map(String.init).joined(separator: ".")
            guard await isAvailable(image) else { continue }
            if !keptRollback {
                keptRollback = true
                continue
            }
            let containers = await Process.runAsync("docker", "ps", "-aq", "--filter", "ancestor=" + image)
            guard containers.terminationStatus == 0, containers.standardOutContents.isEmpty else { continue }
            _ = await Process.runAsync("docker", "image", "rm", "--no-prune", image)
        }
    }
}
