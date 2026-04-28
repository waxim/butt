import Foundation

enum Paths {
    static let appSupportDir: URL = {
        let fm = FileManager.default
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("Butt", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    static let configFile: URL = appSupportDir.appendingPathComponent("config.json")
    static let runsFile: URL = appSupportDir.appendingPathComponent("runs.json")

    static let logsDir: URL = {
        let dir = appSupportDir.appendingPathComponent("logs", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    static func logFile(for runId: UUID) -> URL {
        logsDir.appendingPathComponent("\(runId.uuidString).log")
    }
}
