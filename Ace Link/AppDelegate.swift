import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private lazy var mainMenu = MainMenu(title: "Ace Link")
    private let loading = LoadingIndicator()
    private var playerID: String?
    private var engine: AceStreamEngine?

    func applicationDidFinishLaunching(_: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem?.menu = mainMenu.menu

        if let statusItemButton = statusItem?.button {
            loading.attach(to: statusItemButton)
            if !starting { statusItemButton.image = NSImage(named: "StatusBarIcon") }
            statusItemButton.imageScaling = .scaleProportionallyDown
        }

        // macOS may deliver an open-URL event before didFinishLaunching.
        if !starting && engine == nil && Process.dockerInstalled {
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
                guard let self, self.playerID == id else { return }
                self.playerID = nil
                // A TV may still be watching. The relay idle timer handles live playback.
                if self.monitor == nil { self.stopAceStreamServer() }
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
        stopAceStreamServer(terminating: true)
    }

    private var monitor: PlaybackRecovery?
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
        statusItem?.button?.image = nil
        loading.startAnimation(nil)
        Task {
            defer {
                starting = false
                loading.stopAnimation(nil)
                statusItem?.length = NSStatusItem.squareLength
                statusItem?.button?.title = ""
                statusItem?.button?.image = NSImage(named: "StatusBarIcon")
                statusItem?.button?.toolTip = "Ace Link"
            }
            do {
                statusItem?.button?.toolTip = "Waiting for Docker Desktop…"
                let reusable = try await AceStreamEngine.prepare(reusing: engine) {
                    self.loading.stopAnimation(nil)
                    self.statusItem?.length = NSStatusItem.variableLength
                    self.statusItem?.button?.title = "Building…"
                    self.statusItem?.button?.toolTip = "Building the local ARM64 image…"
                }
                guard pending != nil else { return }
                guard let player = AppConfig.playerBundle else {
                    throw AppError("Choose a player in the Ace Link menu.")
                }
                let ready: AceStreamEngine
                if let reusable {
                    ready = reusable
                } else {
                    ready = try await AceStreamEngine.start(bufferSeconds: AppConfig.buffer)
                }
                guard let stream = pending else {
                    ready.stop()
                    return
                }
                pending = nil
                engine = ready
                play(stream, in: player, using: ready)
            } catch {
                pending = nil
                NSAlert.error(error.localizedDescription)
            }
        }
    }

    private func play(_ stream: StreamFile, in bundle: Bundle, using engine: AceStreamEngine) {
        let url = stream.playbackURL(for: bundle)
        playerID = bundle.bundleIdentifier
        if url.port == AppConstants.Docker.proxyPort {
            let recovery = PlaybackRecovery()
            monitor = recovery
            recovery.startMonitoring { [weak self] action in
                guard let self else { return }
                switch action {
                case .reopen:
                    if self.playerID != nil { self.openStream(stream) }
                    else { self.stopAceStreamServer() }
                case .stop: self.stopAceStreamServer()
                case .wait: break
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

    private func stopAceStreamServer(terminating: Bool = false) {
        resetMonitor()
        pending = nil
        engine?.stop(terminating: terminating)
        engine = nil
        playerID = nil
    }
}
