import Foundation

func waitFor<Value>(timeout: Duration, interval: Duration, error: String,
                    check: () async -> Value?) async throws -> Value {
    let deadline = ContinuousClock.now + timeout
    repeat {
        try Task.checkCancellation()
        if let value = await check() { return value }
        try await Task.sleep(for: interval)
    } while .now < deadline
    throw AppError(error)
}
