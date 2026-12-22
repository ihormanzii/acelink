import Foundation
import Network
import AppKit

// One instance per live playback. A new link or a player exit cancels the old session.
struct RecoveryState {
    enum Action { case wait, reopen, stop }
    private var connected = false
    private var idleSince: Duration?
    private var recoveryStart: Duration?
    private var sleeping = false
    private var online = true

    mutating func pathChanged(online: Bool, now: Duration) {
        self.online = online
        resetAfterChange(now)
    }

    mutating func sleepChanged(sleeping: Bool, now: Duration) {
        self.sleeping = sleeping
        resetAfterChange(now)
    }

    private mutating func resetAfterChange(_ now: Duration) {
        idleSince = nil
        if connected { recoveryStart = now }
    }

    mutating func probe(status: Int?, now: Duration, idleSeconds: Int) -> Action {
        if sleeping || (!online && recoveryStart != nil) { return .wait }
        if let start = recoveryStart {
            // Give the existing connection time to recover before reopening the player.
            guard now - start >= .seconds(4) else { return .wait }
            if status != 200 {
                guard now - start >= .seconds(10) else { return .wait }
                recoveryStart = nil
                connected = false
                return .reopen
            }
            recoveryStart = nil
        }
        if status == 200 { connected = true }
        if status == 204 { connected = false }
        guard idleSeconds > 0, status == 204 else {
            idleSince = nil
            return .wait
        }
        if let start = idleSince, now - start >= .seconds(idleSeconds) { return .stop }
        idleSince = idleSince ?? now
        return .wait
    }
}

@MainActor
final class PlaybackRecovery {
    private let path = NWPathMonitor()
    private let start = ContinuousClock.now
    private var now: Duration { start.duration(to: .now) }
    private var state = RecoveryState()
    private var polling: Task<Void, Never>?
    private var observers: [NSObjectProtocol] = []
    private var initialPath = true

    func startMonitoring(idleTimeout: @escaping @MainActor () -> Int, onAction: @escaping @MainActor (RecoveryState.Action) -> Void) {
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification] {
            let sleeping = name == NSWorkspace.willSleepNotification
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    self.state.sleepChanged(sleeping: sleeping, now: self.now)
                }
            })
        }
        path.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor in
                guard let self else { return }
                defer { initialPath = false }
                if !self.initialPath || !online { self.state.pathChanged(online: online, now: self.now) }
            }
        }
        path.start(queue: .main)
        polling = Task { [weak self] in
            let url = AppConstants.Docker.proxyURL.appendingPathComponent("clients")
            let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 2)
            while !Task.isCancelled {
                let result = try? await URLSession.shared.data(for: request)
                guard let self, !Task.isCancelled else { return }
                let status = (result?.1 as? HTTPURLResponse)?.statusCode
                let action = state.probe(status: status, now: now, idleSeconds: idleTimeout())
                if action != .wait {
                    onAction(action)
                    return
                }
                do { try await Task.sleep(for: .seconds(3)) } catch { return }
            }
        }
    }

    func cancel() {
        polling?.cancel()
        path.cancel()
        for observer in observers { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
        observers.removeAll()
    }
}
