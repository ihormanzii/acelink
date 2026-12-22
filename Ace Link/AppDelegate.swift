import Cocoa
import os

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var loading = LoadingIndicator()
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
            starting = true
            loading.start()
            startAceStreamEngine()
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
        monitor?.invalidate()
        monitor = nil
        idleSince = nil
        pending = stream
        guard !starting else { return }
        starting = true
        loading.start()
        if let engine = engine {
            var req = URLRequest(url: AppConstants.Docker.baseURL.appendingPathComponent("webui/api/service").appendingQuery("method", "get_version"))
            req.timeoutInterval = 1
            URLSession.shared.dataTask(with: req) { _, response, _ in
                DispatchQueue.main.async {
                    if (response as? HTTPURLResponse)?.statusCode == 200 {
                        self.play(engine)
                    } else {
                        self.startAceStreamEngine()
                    }
                }
            }.resume()
        } else {
            startAceStreamEngine()
        }
    }

    private func play(_ engine: AceStreamEngine) {
        starting = false
        loading.stop()
        guard let stream = pending, !stream.hash.isEmpty else { return }
        pending = nil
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
        let metadata = AceStreamPlaylist(aceStreamEngine: engine, stream: stream)
        metadata.task { _ in
            var item = stream
            let name = (metadata.title ?? "Ace Link").components(separatedBy: CharacterSet(charactersIn: "/:").union(.newlines)).joined(separator: "-")
            item.title = "\(name.prefix(90)) [\(item.hash.prefix(7))]"
            item.addToHistory()
        }
    }

    private func checkClients(_ timer: Timer) {
        let url = URL(string: "http://127.0.0.1:\(AppConstants.Docker.proxyPort)/clients")!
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

    private func startAceStreamEngine() {
        statusItem?.button?.toolTip = "Waiting for Docker Desktop…"
        DockerEngine().task { error in
            if let message = error?.errorDescription {
                self.statusItem?.button?.toolTip = "Ace Link"
                self.starting = false; self.loading.stop()
                NSAlert.error(message)
                return
            }

            let image = DockerImage()
            image.onBuild = {
                self.statusItem?.button?.toolTip = "Building the local ARM64 image…"
                self.statusItem?.length = NSStatusItem.variableLength
                self.statusItem?.button?.title = " Building…"
            }
            image.task { error in
                self.statusItem?.button?.title = ""
                self.statusItem?.length = NSStatusItem.squareLength
                self.statusItem?.button?.toolTip = "Ace Link"
                if let message = error?.errorDescription {
                    self.starting = false; self.loading.stop()
                    NSAlert.error(message)
                    return
                }

                guard self.pending != nil else {
                    self.starting = false
                    self.loading.stop()
                    return
                }
                os_log("Starting AceStream server…")
                let launchedContainer = AceStreamEngine()
                launchedContainer.task { error in
                    if let message = error?.errorDescription {
                        self.starting = false; self.loading.stop()
                        NSAlert.error(message)
                        return
                    }

                    self.engine = launchedContainer
                    self.play(launchedContainer)
                }
            }
        }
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
        monitor?.invalidate()
        monitor = nil
        idleSince = nil
        os_log("Stopping AceStream server…")
        if let id = engine?.containerID {
            _ = Process.runCommand("docker", "kill", id)
        }
        engine = nil
        launchedBundle = nil
    }
}
