import Cocoa
import os

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private let loading = LoadingIndicator()
    private var launchedBundle: Bundle?
    private var engine: AceStreamEngine?

    func applicationDidFinishLaunching(_: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem?.menu = MainMenu(title: "Ace Link")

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
            queue: OperationQueue.main,
            using: detectLaunchedBundleTerminated
        )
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

    private var monitor: Timer?
    private var idleSince: TimeInterval?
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
        Task { @MainActor in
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
        launchedBundle = bundle
        if url.port == AppConstants.Docker.proxyPort {
            monitor = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] timer in
                self?.checkClients(timer)
            }
        }
        NSWorkspace.shared.open([url], withApplicationAt: bundle.bundleURL,
                                configuration: NSWorkspace.OpenConfiguration()) { _, error in
            if let error = error {
                DispatchQueue.main.async { NSAlert.error(error.localizedDescription) }
            }
        }
        // History must never block the player.
        Task {
            let title = await engine.title(for: stream)
            stream.addToHistory(title: title)
        }
    }

    private func resetMonitor() {
        monitor?.invalidate()
        monitor = nil
        idleSince = nil
    }

    private func checkClients(_ timer: Timer) {
        let url = AppConstants.Docker.proxyURL.appendingPathComponent("clients")
        URLSession.shared.dataTask(with: URLRequest(url: url, timeoutInterval: 3)) { _, response, _ in
            DispatchQueue.main.async {
                guard self.monitor === timer else { return }
                guard (response as? HTTPURLResponse)?.statusCode == 204 else {
                    self.idleSince = nil
                    return
                }
                let now = ProcessInfo.processInfo.systemUptime
                if let start = self.idleSince {
                    if now - start >= 90 { self.stopAceStreamServer() }
                } else {
                    self.idleSince = now
                }
            }
        }.resume()
    }

    func detectLaunchedBundleTerminated(_ notification: Notification) {
        guard let launchedBundle = launchedBundle else {
            return
        }

        if let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey],
           let terminatedBundleIdentifier = (app as? NSRunningApplication)?.bundleIdentifier,
           terminatedBundleIdentifier == launchedBundle.bundleIdentifier {
            os_log("Bundle %{public}@ terminated by user.", terminatedBundleIdentifier)
            stopAceStreamServer()
        }
    }

    func stopAceStreamServer() {
        resetMonitor()
        os_log("Stopping AceStream server…")
        if let id = engine?.containerID {
            _ = Process.runCommand("docker", "kill", id)
        }
        engine = nil
        launchedBundle = nil
    }
}
