import SwiftUI
import AppKit

@main
struct ButtApp: App {
    @State private var state = AppState()
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra {
            MenuContent()
                .environment(state)
        } label: {
            StatusIcon(status: state.overallStatus)
        }
        .menuBarExtraStyle(.menu)

        Window("Configure Butt", id: "config") {
            ConfigView()
                .environment(state)
        }
        .windowResizability(.contentMinSize)
        .commandsRemoved()

        Window("Butt Logs", id: "logs") {
            LogViewerView()
                .environment(state)
        }
        .windowResizability(.contentMinSize)
        .commandsRemoved()

        WindowGroup(id: "argprompt", for: UUID.self) { $cmdId in
            ArgumentPromptView(commandId: cmdId)
                .environment(state)
                .navigationTitle("Run Command")
        }
        .windowResizability(.contentSize)
        .commandsRemoved()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Menu bar only, no dock icon.
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep running in the menu bar after windows close.
        false
    }
}
