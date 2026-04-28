import SwiftUI
import AppKit

struct MenuContent: View {
    @Environment(AppState.self) private var state
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        if state.store.commands.isEmpty {
            Button("No commands yet — Configure…") {
                openConfig()
            }
            Divider()
        } else {
            ForEach(state.store.groups, id: \.self) { group in
                let cmds = state.store.commands(in: group)
                if !cmds.isEmpty {
                    Menu(group) {
                        ForEach(cmds) { cmd in
                            commandButton(cmd)
                        }
                    }
                }
            }
            Divider()
        }

        if !state.runner.runningRunIds.isEmpty {
            Text("\(state.runner.runningRunIds.count) running…")
                .foregroundStyle(.secondary)
            Divider()
        }

        Button("Configure…") { openConfig() }
            .keyboardShortcut(",", modifiers: .command)
        Button("Show Logs…") { openLogs() }
            .keyboardShortcut("l", modifiers: .command)

        Divider()
        Button("Quit Butt") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q", modifiers: .command)
    }

    @ViewBuilder
    private func commandButton(_ cmd: ButtCommand) -> some View {
        let last = state.logs.lastStatus(forCommandId: cmd.id)
        let running = state.runner.isRunning(commandId: cmd.id)
        Button {
            trigger(cmd)
        } label: {
            HStack {
                Text(cmd.name)
                if running {
                    Image(systemName: "circle.dotted")
                } else if let last {
                    Image(systemName: indicator(for: last))
                }
            }
        }
    }

    private func indicator(for status: RunStatus) -> String {
        switch status {
        case .running:   return "circle.dotted"
        case .success:   return "checkmark.circle.fill"
        case .failure:   return "xmark.circle.fill"
        case .cancelled: return "stop.circle.fill"
        }
    }

    private func trigger(_ cmd: ButtCommand) {
        if cmd.arguments.isEmpty {
            state.runner.run(cmd, arguments: [:])
        } else {
            // Open the prompt window with this command id.
            openWindow(id: "argprompt", value: cmd.id)
            activate()
        }
    }

    private func openConfig() {
        openWindow(id: "config")
        activate()
    }

    private func openLogs() {
        openWindow(id: "logs")
        activate()
    }

    private func activate() {
        NSApp.activate(ignoringOtherApps: true)
    }
}
