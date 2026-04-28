import Foundation

enum RunStatus: String, Codable, Hashable {
    case running
    case success
    case failure
    case cancelled
}

/// A single execution record. `output` is stored separately on disk and not
/// loaded into memory until the user opens the run.
struct CommandRun: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var commandId: UUID
    var commandName: String
    var groupName: String
    var startedAt: Date
    var finishedAt: Date?
    var status: RunStatus
    var exitCode: Int32?
    /// The fully-resolved bash snippet that was run (with arguments substituted).
    var resolvedCommand: String
    var workingDirectory: String
    /// Argument name → value pairs. Secret args are stored as "•••".
    var arguments: [String: String]

    var duration: TimeInterval? {
        guard let finishedAt else { return nil }
        return finishedAt.timeIntervalSince(startedAt)
    }
}
