import SwiftUI
import AppKit

struct LogViewerView: View {
    @Environment(AppState.self) private var state
    @State private var selectedRunId: UUID?
    @State private var output: String = ""
    @State private var refreshTimer: Timer?

    var body: some View {
        NavigationSplitView {
            sidebar
                .frame(minWidth: 280)
        } detail: {
            detail
                .frame(minWidth: 540)
        }
        .frame(minWidth: 880, minHeight: 520)
        .onAppear { reloadSelectedOutput() }
        .onDisappear { refreshTimer?.invalidate(); refreshTimer = nil }
        .onChange(of: selectedRunId) { _, _ in reloadSelectedOutput() }
        .onReceive(NotificationCenter.default.publisher(for: .buttRunFinished)) { _ in
            reloadSelectedOutput()
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(spacing: 0) {
            List(selection: $selectedRunId) {
                ForEach(state.logs.runs) { run in
                    RunRow(run: run).tag(run.id)
                }
            }
            .listStyle(.inset)

            Divider()
            HStack {
                Text("\(state.logs.runs.count) runs")
                    .foregroundStyle(.secondary)
                    .font(.caption)
                Spacer()
                Button("Clear All", role: .destructive) {
                    state.logs.clear()
                    selectedRunId = nil
                    output = ""
                }
                .controlSize(.small)
            }
            .padding(8)
        }
    }

    // MARK: - Detail

    @ViewBuilder
    private var detail: some View {
        if let id = selectedRunId, let run = state.logs.runs.first(where: { $0.id == id }) {
            VStack(alignment: .leading, spacing: 0) {
                runHeader(run)
                Divider()
                outputView
            }
        } else {
            VStack(spacing: 12) {
                Image(systemName: "doc.text")
                    .font(.system(size: 36))
                    .foregroundStyle(.secondary)
                Text("Select a run to view its output.")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func runHeader(_ run: CommandRun) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                StatusBadge(status: run.status)
                Text(run.commandName).font(.headline)
                if !run.groupName.isEmpty {
                    Text("· \(run.groupName)").foregroundStyle(.secondary)
                }
                Spacer()
                if run.status == .running {
                    Button("Cancel", role: .destructive) {
                        state.runner.cancel(runId: run.id)
                    }
                    .controlSize(.small)
                }
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([Paths.logFile(for: run.id)])
                } label: { Image(systemName: "folder") }
                    .help("Reveal log file in Finder")
                    .buttonStyle(.borderless)
            }

            HStack(spacing: 16) {
                Label(run.startedAt.formatted(date: .abbreviated, time: .standard), systemImage: "clock")
                if let dur = run.duration {
                    Label(formatDuration(dur), systemImage: "stopwatch")
                }
                if let exit = run.exitCode {
                    Label("exit \(exit)", systemImage: "number")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            if !run.arguments.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "text.cursor")
                    Text(run.arguments.map { "\($0.key)=\($0.value)" }.sorted().joined(separator: "  "))
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }
        }
        .padding(14)
    }

    private var outputView: some View {
        ScrollView {
            Text(output.isEmpty ? "(no output yet)" : output)
                .font(.system(.body, design: .monospaced))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .textSelection(.enabled)
        }
        .background(Color(nsColor: .textBackgroundColor))
    }

    private func reloadSelectedOutput() {
        guard let id = selectedRunId,
              let run = state.logs.runs.first(where: { $0.id == id }) else {
            output = ""
            return
        }
        output = state.logs.output(for: run)

        // Live-tail running runs.
        refreshTimer?.invalidate()
        if run.status == .running {
            refreshTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
                Task { @MainActor in
                    self.output = self.state.logs.output(for: run)
                }
            }
        } else {
            refreshTimer = nil
        }
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        if seconds < 1 { return String(format: "%.0f ms", seconds * 1000) }
        if seconds < 60 { return String(format: "%.2f s", seconds) }
        let m = Int(seconds) / 60
        let s = Int(seconds) % 60
        return "\(m)m \(s)s"
    }
}

private struct RunRow: View {
    let run: CommandRun

    var body: some View {
        HStack(spacing: 8) {
            StatusBadge(status: run.status, compact: true)
            VStack(alignment: .leading, spacing: 2) {
                Text(run.commandName).font(.callout.weight(.medium))
                Text(run.startedAt.formatted(.relative(presentation: .numeric)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.vertical, 2)
    }
}

private struct StatusBadge: View {
    let status: RunStatus
    var compact: Bool = false

    var body: some View {
        let (icon, color, label) = info
        if compact {
            Image(systemName: icon).foregroundStyle(color)
        } else {
            Label(label, systemImage: icon)
                .labelStyle(.titleAndIcon)
                .foregroundStyle(color)
                .font(.callout.weight(.semibold))
        }
    }

    private var info: (String, Color, String) {
        switch status {
        case .running:   return ("circle.dotted",            .yellow, "Running")
        case .success:   return ("checkmark.circle.fill",    .green,  "Success")
        case .failure:   return ("exclamationmark.circle.fill", .red, "Failed")
        case .cancelled: return ("stop.circle.fill",         .orange, "Cancelled")
        }
    }
}
