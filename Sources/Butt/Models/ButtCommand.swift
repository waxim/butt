import Foundation

/// A single argument the user must provide when running a command.
/// `placeholder` is a human-readable hint for the format.
struct CommandArgument: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String                // referenced inside command via {{name}}
    var placeholder: String = ""    // format hint shown to user
    var defaultValue: String = ""
    var secret: Bool = false        // hide as password field at prompt time
}

/// A user-defined command we can run from the menu bar.
struct ButtCommand: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String
    var group: String = "General"
    var workingDirectory: String = ""
    /// The bash snippet to run. Use `{{argName}}` to reference arguments.
    var command: String
    var arguments: [CommandArgument] = []
    /// The shell to invoke. Defaults to /bin/zsh which matches macOS default.
    var shellPath: String = "/bin/zsh"
    /// Whether to source the user's login profile so PATH/aliases match Terminal.
    var loginShell: Bool = true
    /// Optional notes for the user only.
    var notes: String = ""
}
