import SwiftUI
import AppKit

struct ArgumentPromptView: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismissWindow) private var dismissWindow

    let commandId: UUID?
    @State private var values: [String: String] = [:]
    @FocusState private var firstFieldFocus: Bool

    var body: some View {
        Group {
            if let id = commandId, let cmd = state.store.command(byId: id) {
                form(for: cmd)
            } else {
                Text("This command no longer exists.")
                    .padding()
            }
        }
    }

    private func form(for cmd: ButtCommand) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "terminal.fill")
                Text(cmd.name).font(.title3.bold())
                Spacer()
            }

            if !cmd.group.isEmpty {
                Text(cmd.group).foregroundStyle(.secondary).font(.callout)
            }

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(cmd.arguments.enumerated()), id: \.element.id) { idx, arg in
                    argumentField(arg, isFirst: idx == 0)
                }
            }

            HStack {
                Spacer()
                Button("Cancel") {
                    dismissWindow(id: "argprompt")
                }
                .keyboardShortcut(.cancelAction)
                Button {
                    state.runner.run(cmd, arguments: resolvedValues(for: cmd))
                    dismissWindow(id: "argprompt")
                } label: {
                    Label("Run", systemImage: "play.fill")
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(minWidth: 380)
        .onAppear {
            for arg in cmd.arguments where values[arg.name] == nil {
                values[arg.name] = arg.defaultValue
            }
            DispatchQueue.main.async { firstFieldFocus = true }
        }
    }

    @ViewBuilder
    private func argumentField(_ arg: CommandArgument, isFirst: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(arg.name).font(.callout.weight(.medium))
            Group {
                if arg.secret {
                    SecureField(arg.placeholder, text: binding(for: arg))
                } else {
                    TextField(arg.placeholder, text: binding(for: arg))
                }
            }
            .textFieldStyle(.roundedBorder)
            .focused($firstFieldFocus, equals: isFirst)

            if !arg.placeholder.isEmpty {
                Text(arg.placeholder).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func binding(for arg: CommandArgument) -> Binding<String> {
        Binding(
            get: { values[arg.name] ?? arg.defaultValue },
            set: { values[arg.name] = $0 }
        )
    }

    private func resolvedValues(for cmd: ButtCommand) -> [String: String] {
        var out: [String: String] = [:]
        for arg in cmd.arguments {
            out[arg.name] = values[arg.name] ?? arg.defaultValue
        }
        return out
    }
}
