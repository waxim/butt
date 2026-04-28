import Foundation
import Observation

@Observable
@MainActor
final class CommandRunner {
    /// Active processes keyed by run id, so we can cancel them.
    private var active: [UUID: Process] = [:]
    /// Currently-running run ids — used to drive UI status.
    private(set) var runningRunIds: Set<UUID> = []

    private let logStore: LogStore

    init(logStore: LogStore) {
        self.logStore = logStore
    }

    func isRunning(commandId: UUID) -> Bool {
        logStore.runs.contains { $0.commandId == commandId && $0.status == .running }
    }

    /// Kick off a command. Returns the run id immediately; output is captured
    /// asynchronously and persisted as it arrives.
    @discardableResult
    func run(_ cmd: ButtCommand, arguments: [String: String]) -> UUID {
        let resolved = Self.resolve(command: cmd.command, with: arguments)
        let workdir = expand(cmd.workingDirectory)

        // Sanitize secret args before storing.
        var argsForRecord: [String: String] = [:]
        for arg in cmd.arguments {
            argsForRecord[arg.name] = arg.secret ? "•••" : (arguments[arg.name] ?? "")
        }

        var run = CommandRun(
            commandId: cmd.id,
            commandName: cmd.name,
            groupName: cmd.group,
            startedAt: Date(),
            status: .running,
            resolvedCommand: resolved,
            workingDirectory: workdir.isEmpty ? NSHomeDirectory() : workdir,
            arguments: argsForRecord
        )
        logStore.append(run)
        runningRunIds.insert(run.id)

        // Open the on-disk log file and write a header.
        let logURL = Paths.logFile(for: run.id)
        FileManager.default.createFile(atPath: logURL.path, contents: nil)
        guard let logHandle = try? FileHandle(forWritingTo: logURL) else {
            run.status = .failure
            run.finishedAt = Date()
            run.exitCode = -1
            logStore.update(run)
            runningRunIds.remove(run.id)
            return run.id
        }

        let header = """
        # Butt run
        # Command:    \(cmd.name)
        # Group:      \(cmd.group)
        # Working:    \(run.workingDirectory)
        # Started:    \(run.startedAt)
        # Shell:      \(cmd.shellPath) \(cmd.loginShell ? "-l " : "")-c
        # ---
        \(resolved)
        # ---


        """
        if let data = header.data(using: .utf8) { try? logHandle.write(contentsOf: data) }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: cmd.shellPath)
        var args = ["-c", resolved]
        if cmd.loginShell { args.insert("-l", at: 0) }
        process.arguments = args

        // Working directory: expand ~ if needed.
        if !run.workingDirectory.isEmpty {
            process.currentDirectoryURL = URL(fileURLWithPath: run.workingDirectory)
        }

        // Inherit env, but ensure HOME / PATH set sensibly when launched outside Terminal.
        var env = ProcessInfo.processInfo.environment
        env["BUTT_RUN_ID"] = run.id.uuidString
        env["TERM"] = env["TERM"] ?? "xterm-256color"
        process.environment = env

        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        let runId = run.id

        // Stream stdout/stderr → log file.
        outPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            try? logHandle.write(contentsOf: data)
        }
        errPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            try? logHandle.write(contentsOf: data)
        }

        process.terminationHandler = { [weak self] proc in
            // Drain any remaining bytes so we don't lose output written between
            // the last readability event and termination.
            let leftoverOut = (try? outPipe.fileHandleForReading.readToEnd()) ?? Data()
            if !leftoverOut.isEmpty { try? logHandle.write(contentsOf: leftoverOut) }
            let leftoverErr = (try? errPipe.fileHandleForReading.readToEnd()) ?? Data()
            if !leftoverErr.isEmpty { try? logHandle.write(contentsOf: leftoverErr) }

            outPipe.fileHandleForReading.readabilityHandler = nil
            errPipe.fileHandleForReading.readabilityHandler = nil

            let footer = "\n# ---\n# Exit: \(proc.terminationStatus) (\(proc.terminationReason == .uncaughtSignal ? "signal" : "exit"))\n"
            if let d = footer.data(using: .utf8) { try? logHandle.write(contentsOf: d) }
            try? logHandle.close()

            Task { @MainActor in
                guard let self else { return }
                var updated = run
                updated.finishedAt = Date()
                updated.exitCode = proc.terminationStatus
                if proc.terminationReason == .uncaughtSignal {
                    updated.status = .cancelled
                } else {
                    updated.status = proc.terminationStatus == 0 ? .success : .failure
                }
                self.logStore.update(updated)
                self.active.removeValue(forKey: runId)
                self.runningRunIds.remove(runId)
                NotificationCenter.default.post(name: .buttRunFinished, object: updated)
            }
        }

        do {
            try process.run()
            active[runId] = process
        } catch {
            let msg = "\nButt: failed to launch process: \(error.localizedDescription)\n"
            if let d = msg.data(using: .utf8) { try? logHandle.write(contentsOf: d) }
            try? logHandle.close()
            run.status = .failure
            run.finishedAt = Date()
            run.exitCode = -1
            logStore.update(run)
            runningRunIds.remove(run.id)
        }
        return runId
    }

    func cancel(runId: UUID) {
        guard let proc = active[runId] else { return }
        proc.terminate()
    }

    // MARK: - Helpers

    /// Substitute `{{name}}` placeholders with provided values. Unknown
    /// placeholders are left intact so the user sees the failure clearly.
    static func resolve(command: String, with arguments: [String: String]) -> String {
        var result = command
        for (k, v) in arguments {
            // Match {{name}} with optional surrounding whitespace.
            let pattern = "\\{\\{\\s*\(NSRegularExpression.escapedPattern(for: k))\\s*\\}\\}"
            if let re = try? NSRegularExpression(pattern: pattern) {
                let range = NSRange(result.startIndex..., in: result)
                result = re.stringByReplacingMatches(in: result, range: range, withTemplate: NSRegularExpression.escapedTemplate(for: v))
            }
        }
        return result
    }

    private func expand(_ path: String) -> String {
        guard !path.isEmpty else { return "" }
        return (path as NSString).expandingTildeInPath
    }
}

extension Notification.Name {
    static let buttRunFinished = Notification.Name("buttRunFinished")
}
