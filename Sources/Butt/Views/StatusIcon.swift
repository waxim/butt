import SwiftUI

struct StatusIcon: View {
    let status: RunStatus?

    var body: some View {
        // Compose the base "play.rectangle" with a tiny status dot overlay so
        // the user can see at a glance whether the last run was OK.
        Image(systemName: symbolName)
            .symbolRenderingMode(.palette)
            .foregroundStyle(primaryColor, secondaryColor)
    }

    private var symbolName: String {
        switch status {
        case .running:  return "play.circle.fill"
        case .success:  return "checkmark.circle.fill"
        case .failure:  return "exclamationmark.circle.fill"
        case .cancelled: return "stop.circle.fill"
        case .none:     return "terminal.fill"
        }
    }

    private var primaryColor: Color {
        switch status {
        case .running:  return .yellow
        case .success:  return .green
        case .failure:  return .red
        case .cancelled: return .orange
        case .none:     return .primary
        }
    }

    private var secondaryColor: Color { .primary }
}
