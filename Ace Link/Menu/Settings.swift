import SwiftUI

struct SettingsView: View {
    @AppStorage(AppConfig.liveBuffer) private var buffer = AppConfig.defaultBuffer
    @AppStorage(AppConfig.idleTimeout) private var idle = AppConfig.defaultIdle
    @AppStorage(AppConfig.showStats) private var showStats = AppConfig.defaultStats
    @AppStorage(AppConfig.playerKey) private var playerID = ""
    let choosePlayer: () -> Void

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    Text(Bundle.application(id: playerID)?.name ?? "None")
                    Button("Choose…", action: choosePlayer)
                } label: {
                    Label("Media player", systemImage: "play.rectangle")
                }
                Stepper(value: $buffer, in: AppConfig.bufferRange) {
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
                Text("The timer starts when the last player disconnects from the live relay. A TV connected to the live relay can keep watching after you quit the Mac player.")
            }
            HStack {
                Button("Restore Defaults") {
                    buffer = AppConfig.defaultBuffer
                    idle = AppConfig.defaultIdle
                    showStats = AppConfig.defaultStats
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
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}
