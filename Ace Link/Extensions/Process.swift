import Foundation

struct CommandResult {
    let terminationStatus: Int32
    let standardOutContents: String
}

extension Process {
    private static let searchPath = [
        ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin", "/usr/local/bin",
        "/opt/homebrew/bin", "/opt/local/bin", "/Applications/Docker.app/Contents/Resources/bin",
        FileManager.default.homeDirectoryForCurrentUser.path + "/.docker/bin"
    ].joined(separator: ":")

    static var dockerInstalled: Bool {
        searchPath.split(separator: ":").contains {
            FileManager.default.isExecutableFile(atPath: String($0) + "/docker")
        }
    }

    static func runCommand(_ arguments: String...) -> CommandResult {
        execute(arguments)
    }

    static func runAsync(_ arguments: String...) async -> CommandResult {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: execute(arguments))
            }
        }
    }

    private static func execute(_ arguments: [String]) -> CommandResult {
        let process = Process()
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = searchPath
        env["HOME"] = home
        env["DOCKER_DEFAULT_PLATFORM"] = "linux/arm64"
        let socket = home + "/.docker/run/docker.sock"
        if FileManager.default.fileExists(atPath: socket) {
            env["DOCKER_HOST"] = "unix://" + socket
            env.removeValue(forKey: "DOCKER_CONTEXT")
        }
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = arguments
        process.environment = env
        process.standardInput = FileHandle.nullDevice
        let pipe = Pipe()
        process.standardOutput = pipe
        // BuildKit writes progress to stderr. Drain it while the process runs.
        let building = arguments.dropFirst().first == "build"
        process.standardError = building ? pipe : FileHandle.nullDevice
        do {
            try process.run()
            let output = pipe.readFile(tailBytes: building ? 8192 : nil)
            process.waitUntilExit()
            return CommandResult(terminationStatus: process.terminationStatus, standardOutContents: output)
        } catch {
            return CommandResult(terminationStatus: -1, standardOutContents: error.localizedDescription)
        }
    }
}
