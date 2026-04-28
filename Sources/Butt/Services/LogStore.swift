import Foundation
import Observation

/// Cap on how many run records we keep on disk.
private let maxRunsToKeep = 200

@Observable
@MainActor
final class LogStore {
    /// Most-recent run first.
    private(set) var runs: [CommandRun] = []

    init() { load() }

    func append(_ run: CommandRun) {
        runs.insert(run, at: 0)
        trim()
        save()
    }

    func update(_ run: CommandRun) {
        guard let i = runs.firstIndex(where: { $0.id == run.id }) else { return }
        runs[i] = run
        save()
    }

    func recent(forCommandId id: UUID, limit: Int = 5) -> [CommandRun] {
        runs.filter { $0.commandId == id }.prefix(limit).map { $0 }
    }

    func lastStatus(forCommandId id: UUID) -> RunStatus? {
        runs.first(where: { $0.commandId == id })?.status
    }

    func output(for run: CommandRun) -> String {
        let url = Paths.logFile(for: run.id)
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    func clear() {
        for r in runs {
            try? FileManager.default.removeItem(at: Paths.logFile(for: r.id))
        }
        runs.removeAll()
        save()
    }

    private func trim() {
        guard runs.count > maxRunsToKeep else { return }
        let toRemove = runs[maxRunsToKeep...]
        for r in toRemove {
            try? FileManager.default.removeItem(at: Paths.logFile(for: r.id))
        }
        runs = Array(runs.prefix(maxRunsToKeep))
    }

    // MARK: - Persistence

    private func load() {
        guard let data = try? Data(contentsOf: Paths.runsFile) else { return }
        do {
            self.runs = try JSONDecoder.iso.decode([CommandRun].self, from: data)
        } catch {
            NSLog("Butt: failed to load runs: \(error.localizedDescription)")
        }
    }

    private func save() {
        do {
            let data = try JSONEncoder.iso.encode(runs)
            try data.write(to: Paths.runsFile, options: .atomic)
        } catch {
            NSLog("Butt: failed to save runs: \(error.localizedDescription)")
        }
    }
}

extension JSONEncoder {
    static let iso: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }()
}

extension JSONDecoder {
    static let iso: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()
}
