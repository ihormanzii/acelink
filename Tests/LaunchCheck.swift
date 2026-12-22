import Foundation

@main
struct LaunchCheck {
    @MainActor
    static func main() async throws {
        let expected = CommandLine.arguments[1]
        precondition(AppConstants.Docker.image == "ihormanzii/acelink-arm64:" + expected)
        var builds = 0
        do {
            precondition(Process.dockerInstalled)
            let engine = try await AceStreamEngine.prepare(reusing: nil) { builds += 1 }
            precondition(engine == nil)
            precondition(CommandLine.arguments[2] != "failure")
            try await DockerImage.ensureAvailable { preconditionFailure("Unexpected rebuild") }
        } catch {
            guard CommandLine.arguments[2] == "failure", error is AppError else { throw error }
            precondition(error.localizedDescription.hasSuffix("build failed at end"))
        }
        precondition(builds == (CommandLine.arguments[2] == "reuse" ? 0 : 1))
    }
}
