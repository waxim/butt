import SwiftUI
import AppKit

struct ConfigView: View {
    @Environment(AppState.self) private var state
    @State private var selection: UUID?
    @State private var draft: ButtCommand?

    var body: some View {
        NavigationSplitView {
            sidebar
                .frame(minWidth: 220)
        } detail: {
            detail
                .frame(minWidth: 480)
        }
        .frame(minWidth: 760, minHeight: 460)
        .onChange(of: selection) { _, newValue in
            if let id = newValue, let cmd = state.store.command(byId: id) {
                draft = cmd
            } else {
                draft = nil
            }
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(spacing: 0) {
            List(selection: $selection) {
                ForEach(state.store.groups, id: \.self) { group in
                    Section(group) {
                        ForEach(state.store.commands(in: group)) { cmd in
                            HStack {
                                Image(systemName: "terminal")
                                Text(cmd.name)
                            }
                            .tag(cmd.id)
                        }
                    }
                }
            }
            .listStyle(.sidebar)

            Divider()

            HStack {
                Button {
                    addNew()
                } label: { Image(systemName: "plus") }
                    .help("Add command")

                Button {
                    if let id = selection { state.store.delete(id: id); selection = nil }
                } label: { Image(systemName: "minus") }
                    .disabled(selection == nil)
                    .help("Delete command")

                Spacer()
            }
            .padding(8)
            .buttonStyle(.borderless)
        }
    }

    // MARK: - Detail

    @ViewBuilder
    private var detail: some View {
        if let binding = draftBinding() {
            CommandEditor(command: binding) {
                state.store.update(binding.wrappedValue)
            } onRunNow: {
                triggerSavedCommand(binding.wrappedValue)
            }
            .padding(20)
        } else {
            VStack(spacing: 12) {
                Image(systemName: "sidebar.leading")
                    .font(.system(size: 36))
                    .foregroundStyle(.secondary)
                Text("Select a command, or add a new one.")
                    .foregroundStyle(.secondary)
                Button("Add Command") { addNew() }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func draftBinding() -> Binding<ButtCommand>? {
        guard draft != nil else { return nil }
        return Binding(
            get: { draft! },
            set: { draft = $0 }
        )
    }

    private func addNew() {
        let newCmd = ButtCommand(
            name: "New Command",
            group: state.store.groups.first ?? "General",
            workingDirectory: NSHomeDirectory(),
            command: "echo hello"
        )
        state.store.add(newCmd)
        selection = newCmd.id
    }

    private func triggerSavedCommand(_ cmd: ButtCommand) {
        // Save first so the runner uses the latest definition.
        state.store.update(cmd)
        if cmd.arguments.isEmpty {
            state.runner.run(cmd, arguments: [:])
        } else {
            // Use the existing argument prompt window.
            NotificationCenter.default.post(name: .buttOpenArgPrompt, object: cmd.id)
        }
    }
}

extension Notification.Name {
    static let buttOpenArgPrompt = Notification.Name("buttOpenArgPrompt")
}
