import Foundation
import Observation

/// Top-level container that owns the singletons shared across views.
@Observable
@MainActor
final class AppState {
    let store: CommandStore
    let logs: LogStore
    let runner: CommandRunner

    /// Set externally when the user clicks a command that needs arguments.
    /// Drives the argument-prompt window.
    var promptingCommandId: UUID?

    init() {
        let store = CommandStore()
        let logs = LogStore()
        let runner = CommandRunner(logStore: logs)
        self.store = store
        self.logs = logs
        self.runner = runner
    }

    /// Aggregated icon status: running > failure > success > idle.
    var overallStatus: RunStatus? {
        if !runner.runningRunIds.isEmpty { return .running }
        return logs.runs.first?.status
    }
}
