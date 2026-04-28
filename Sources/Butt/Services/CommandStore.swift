import Foundation
import Observation

/// On-disk shape for the user's configuration.
struct ButtConfig: Codable {
    var commands: [ButtCommand] = []
    var groupOrder: [String] = []
}

@Observable
@MainActor
final class CommandStore {
    private(set) var commands: [ButtCommand] = []
    private(set) var groupOrder: [String] = []

    init() { load() }

    // MARK: - Group helpers

    var groups: [String] {
        var seen = Set<String>()
        var ordered: [String] = []
        for g in groupOrder where seen.insert(g).inserted { ordered.append(g) }
        for c in commands where seen.insert(c.group).inserted { ordered.append(c.group) }
        return ordered
    }

    func commands(in group: String) -> [ButtCommand] {
        commands.filter { $0.group == group }.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    func command(byId id: UUID) -> ButtCommand? {
        commands.first(where: { $0.id == id })
    }

    // MARK: - CRUD

    func add(_ cmd: ButtCommand) {
        commands.append(cmd)
        registerGroup(cmd.group)
        save()
    }

    func update(_ cmd: ButtCommand) {
        guard let i = commands.firstIndex(where: { $0.id == cmd.id }) else { return }
        commands[i] = cmd
        registerGroup(cmd.group)
        save()
    }

    func delete(id: UUID) {
        commands.removeAll { $0.id == id }
        save()
    }

    func renameGroup(_ old: String, to new: String) {
        guard !new.isEmpty, old != new else { return }
        for i in commands.indices where commands[i].group == old {
            commands[i].group = new
        }
        if let i = groupOrder.firstIndex(of: old) {
            groupOrder[i] = new
        } else {
            groupOrder.append(new)
        }
        save()
    }

    private func registerGroup(_ group: String) {
        if !groupOrder.contains(group) { groupOrder.append(group) }
    }

    // MARK: - Persistence

    private func load() {
        let url = Paths.configFile
        guard let data = try? Data(contentsOf: url) else {
            seedDefaultsIfEmpty()
            return
        }
        do {
            let cfg = try JSONDecoder().decode(ButtConfig.self, from: data)
            self.commands = cfg.commands
            self.groupOrder = cfg.groupOrder
        } catch {
            NSLog("Butt: failed to load config: \(error.localizedDescription)")
            seedDefaultsIfEmpty()
        }
    }

    private func seedDefaultsIfEmpty() {
        guard commands.isEmpty else { return }
        commands = [
            ButtCommand(
                name: "Hello",
                group: "Examples",
                workingDirectory: NSHomeDirectory(),
                command: "echo \"Hello {{name}}!\"; date",
                arguments: [
                    CommandArgument(name: "name", placeholder: "your name", defaultValue: "world")
                ]
            ),
            ButtCommand(
                name: "Disk usage (home)",
                group: "Examples",
                workingDirectory: NSHomeDirectory(),
                command: "du -sh ~ 2>/dev/null"
            )
        ]
        groupOrder = ["Examples"]
        save()
    }

    func save() {
        let cfg = ButtConfig(commands: commands, groupOrder: groupOrder)
        do {
            let enc = JSONEncoder()
            enc.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try enc.encode(cfg)
            try data.write(to: Paths.configFile, options: .atomic)
        } catch {
            NSLog("Butt: failed to save config: \(error.localizedDescription)")
        }
    }
}
