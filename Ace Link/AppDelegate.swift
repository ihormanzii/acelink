import Cocoa
import os

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private lazy var mainMenu = MainMenu(title: "Ace Link")
    private let loading = LoadingIndicator()
    private var playerID: String?
    private var engine: AceStreamEngine?

    func applicationDidFinishLaunching(_: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem?.menu = mainMenu.menu

        if let statusItemButton = statusItem?.button {
            loading.statusItemButton = statusItemButton
            statusItemButton.image = NSImage(named: "StatusBarIcon")
            statusItemButton.imageScaling = .scaleProportionallyDown
        }

        // macOS may deliver an open-URL event before didFinishLaunching.
        if !starting && engine == nil && Process.runCommand("docker", "--version").terminationStatus == 0 {
            prepareEngine()
        }

        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            guard let id = app?.bundleIdentifier else { return }
            Task { @MainActor in
                guard self?.playerID == id else { return }
                self?.stopAceStreamServer()
            }
        }
    }

    func application(_: NSApplication, open urls: [URL]) {
        if let url = urls.first, let stream = ExtractStream.from(applicationURL: url) {
            openStream(stream)
        } else {
            NSAlert.error("Unrecognized stream format.")
        }
    }

    func applicationWillTerminate(_: Notification) {
        stopAceStreamServer()
    }

    private var monitor: Task<Void, Never>?
    private var pending: StreamFile?
    private var starting = false

    func openStream(_ stream: StreamFile) {
        resetMonitor()
        pending = stream
        prepareEngine()
    }

    // While Docker starts, only the most recently requested stream is needed.
    private func prepareEngine() {
        guard !starting else { return }
        starting = true
        loading.start()
        Task {
            defer {
                starting = false
                loading.stop()
                setBuilding(false)
            }
            do {
                if let engine, await engine.isRunning() {
                    play(engine)
                    return
                }
                statusItem?.button?.toolTip = "Waiting for Docker Desktop…"
                try await DockerEngine.ensureRunning()
                try await DockerImage.ensureAvailable { self.setBuilding(true) }
                guard pending != nil else { return }
                let ready = try await AceStreamEngine.start()
                engine = ready
                play(ready)
            } catch {
                pending = nil
                NSAlert.error(error.localizedDescription)
            }
        }
    }

    private func setBuilding(_ building: Bool) {
        statusItem?.length = building ? NSStatusItem.variableLength : NSStatusItem.squareLength
        statusItem?.button?.title = building ? " Building…" : ""
        statusItem?.button?.toolTip = building ? "Building the local ARM64 image…" : "Ace Link"
    }

    private func play(_ engine: AceStreamEngine) {
        guard let stream = pending else { return }
        pending = nil
        guard !stream.hash.isEmpty else { return }
        guard let bundle = AppConfig.playerBundle else {
            NSAlert.error("Choose a player in the Ace Link menu.")
            return
        }
        let url = stream.getURLForBundleType(bundle)
        playerID = bundle.bundleIdentifier
        if url.port == AppConstants.Docker.proxyPort {
            monitor = Task { [weak self] in
                if await Self.relayBecameIdle(), !Task.isCancelled {
                    self?.stopAceStreamServer()
                }
            }
        }
        Task {
            do {
                _ = try await NSWorkspace.shared.open([url], withApplicationAt: bundle.bundleURL,
                                                      configuration: NSWorkspace.OpenConfiguration())
            } catch {
                NSAlert.error(error.localizedDescription)
            }
        }
        // History must never block the player.
        Task {
            let title = await engine.title(for: stream)
            stream.addToHistory(title: title)
        }
    }

    private func resetMonitor() {
        monitor?.cancel()
        monitor = nil
    }

    // Each playback session owns its own idle interval. A failed probe resets it.
    private static func relayBecameIdle() async -> Bool {
        let url = AppConstants.Docker.proxyURL.appendingPathComponent("clients")
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 3)
        var idleSince: ContinuousClock.Instant?
        while !Task.isCancelled {
            do {
                try await Task.sleep(for: .seconds(15))
                let (_, response) = try await URLSession.shared.data(for: request)
                let timeout = Preferences.idleSeconds
                if timeout > 0, (response as? HTTPURLResponse)?.statusCode == 204 {
                    let now = ContinuousClock.now
                    if let idleSince, now - idleSince >= .seconds(timeout) { return true }
                    idleSince = idleSince ?? now
                } else {
                    idleSince = nil
                }
            } catch {
                idleSince = nil
            }
        }
        return false
    }

    func stopAceStreamServer() {
        resetMonitor()
        os_log("Stopping AceStream server…")
        if let id = engine?.containerID {
            _ = Process.runCommand("docker", "kill", id)
        }
        engine = nil
        playerID = nil
    }
}
