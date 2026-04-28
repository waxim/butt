import SwiftUI
import AppKit

struct CommandEditor: View {
    @Binding var command: ButtCommand
    var onSave: () -> Void
    var onRunNow: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                Divider()
                identitySection
                Divider()
                executionSection
                Divider()
                argumentsSection
                Divider()
                notesSection
            }
            .frame(maxWidth: 720, alignment: .leading)
            .padding(.bottom, 24)
        }
    }

    // MARK: - Sections

    private var header: some View {
        HStack {
            Text(command.name.isEmpty ? "Untitled" : command.name)
                .font(.title2.bold())
            Spacer()
            Button("Save") { onSave() }
                .keyboardShortcut("s", modifiers: .command)
            Button {
                onSave()
                onRunNow()
            } label: {
                Label("Run", systemImage: "play.fill")
            }
            .keyboardShortcut("r", modifiers: .command)
            .buttonStyle(.borderedProminent)
        }
    }

    private var identitySection: some View {
        formGrid {
            row("Name") {
                TextField("e.g. Deploy staging", text: $command.name)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(onSave)
            }
            row("Group") {
                TextField("e.g. Deployment", text: $command.group)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(onSave)
            }
        }
    }

    private var executionSection: some View {
        formGrid {
            row("Working Folder") {
                HStack {
                    TextField("~/Development/myproject", text: $command.workingDirectory)
                        .textFieldStyle(.roundedBorder)
                    Button("Choose…") { pickFolder() }
                }
            }
            row("Shell") {
                HStack {
                    TextField("/bin/zsh", text: $command.shellPath)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 240)
                    Toggle("Login shell (-l)", isOn: $command.loginShell)
                    Spacer()
                }
            }
            row("Command") {
                TextEditor(text: $command.command)
                    .font(.system(.body, design: .monospaced))
                    .frame(minHeight: 110)
                    .padding(6)
                    .background(Color(nsColor: .textBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(.separator))
            }
            row("") {
                Text("Use `{{name}}` to reference an argument. Multi-line OK.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var argumentsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Arguments").font(.headline)
                Spacer()
                Button {
                    command.arguments.append(CommandArgument(name: "arg\(command.arguments.count + 1)"))
                } label: {
                    Label("Add Argument", systemImage: "plus")
                }
                .controlSize(.small)
            }

            if command.arguments.isEmpty {
                Text("No arguments. Add one to be prompted at run time.")
                    .foregroundStyle(.secondary)
                    .font(.callout)
            } else {
                VStack(spacing: 8) {
                    ForEach($command.arguments) { $arg in
                        argumentRow($arg: $arg)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func argumentRow(@Binding arg: CommandArgument) -> some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                TextField("name", text: $arg.name)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 140)
                Toggle("Secret", isOn: $arg.secret)
                    .toggleStyle(.checkbox)
                    .controlSize(.small)
            }
            VStack(alignment: .leading, spacing: 4) {
                TextField("placeholder / format hint", text: $arg.placeholder)
                    .textFieldStyle(.roundedBorder)
                TextField("default value", text: $arg.defaultValue)
                    .textFieldStyle(.roundedBorder)
            }
            Button {
                command.arguments.removeAll { $0.id == arg.id }
            } label: { Image(systemName: "trash") }
                .buttonStyle(.borderless)
        }
        .padding(8)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Notes").font(.headline)
            TextEditor(text: $command.notes)
                .font(.callout)
                .frame(minHeight: 60)
                .padding(6)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(.separator))
        }
    }

    // MARK: - Layout helpers

    @ViewBuilder
    private func formGrid<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 10) {
            content()
        }
    }

    @ViewBuilder
    private func row<Content: View>(_ label: String, @ViewBuilder _ content: () -> Content) -> some View {
        GridRow {
            Text(label)
                .frame(width: 120, alignment: .trailing)
                .foregroundStyle(.secondary)
                .gridColumnAlignment(.trailing)
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func pickFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose"
        if !command.workingDirectory.isEmpty {
            let expanded = (command.workingDirectory as NSString).expandingTildeInPath
            panel.directoryURL = URL(fileURLWithPath: expanded)
        }
        if panel.runModal() == .OK, let url = panel.url {
            command.workingDirectory = url.path
        }
    }
}
