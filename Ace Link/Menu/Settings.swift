import SwiftUI

enum Preferences {
    static let liveBuffer = "liveBufferSeconds"
    static let idleTimeout = "idleTimeoutSeconds"
    static let showStats = "showStreamStatistics"
    static let defaultBuffer = 6
    static let defaultIdle = 90

    static var buffer: Int {
        let value = UserDefaults.standard.integer(forKey: liveBuffer)
        return (2...30).contains(value) ? value : defaultBuffer
    }

    static var idleSeconds: Int {
        UserDefaults.standard.object(forKey: idleTimeout) as? Int ?? defaultIdle
    }

    static var statsEnabled: Bool {
        UserDefaults.standard.object(forKey: showStats) as? Bool ?? true
    }
}

struct SettingsView: View {
    @AppStorage(Preferences.liveBuffer) private var buffer = Preferences.defaultBuffer
    @AppStorage(Preferences.idleTimeout) private var idle = Preferences.defaultIdle
    @AppStorage(Preferences.showStats) private var showStats = true
    @AppStorage(AppConfig.bundleIdentifier.rawValue) private var playerID = ""
    let choosePlayer: () -> Void

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    Text(NSWorkspace.shared.getBundle(bundleID: playerID)?.name ?? "None")
                    Button("Choose…", action: choosePlayer)
                } label: {
                    Label("Media player", systemImage: "play.rectangle")
                }
                Stepper(value: $buffer, in: 2...30) {
                    LabeledContent("Live buffer", value: "\(buffer) s")
                }
            } header: { Text("Playback") } footer: {
                Text("A longer buffer can smooth out interruptions. Changes apply the next time the engine starts.")
            }
            Section {
                Toggle("Show stream statistics", isOn: $showStats)
                Picker("Stop engine after inactivity", selection: $idle) {
                    Text("30 seconds").tag(30)
                    Text("90 seconds").tag(90)
                    Text("5 minutes").tag(300)
                    Text("Never").tag(0)
                }
            } header: { Text("Menu bar") } footer: {
                Text("The timer starts when the last player disconnects from the live relay. Quitting the player also stops the engine.")
            }
            HStack {
                Button("Restore Defaults") {
                    buffer = Preferences.defaultBuffer
                    idle = Preferences.defaultIdle
                    showStats = true
                }
                Spacer()
                Text("Ace Link \(AppConstants.version)").foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 400)
    }
}

@MainActor
final class SettingsWindow {
    private var window: NSWindow?

    func show(choosePlayer: @escaping () -> Void) {
        if window == nil {
            let view = SettingsView(choosePlayer: choosePlayer)
            let panel = NSWindow(contentViewController: NSHostingController(rootView: view))
            panel.title = "Ace Link Settings"
            panel.styleMask = [.titled, .closable, .miniaturizable]
            panel.isReleasedWhenClosed = false
            panel.center()
            window = panel
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
