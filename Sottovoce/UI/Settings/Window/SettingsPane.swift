/// The panes of the Settings window, in sidebar order.
enum SettingsPane: CaseIterable, Identifiable, Hashable {
    case dictation, model, vocabulary, permissions, about

    var id: Self { self }

    /// The sidebar label and the window title while the pane is shown.
    var title: String {
        switch self {
        case .dictation: return "Dictation"
        case .model: return "Model"
        case .vocabulary: return "Vocabulary"
        case .permissions: return "Permissions"
        case .about: return "About"
        }
    }

    /// The SF Symbol in the pane's sidebar icon.
    var symbol: String {
        switch self {
        case .dictation: return "waveform"
        case .model: return "cpu"
        case .vocabulary: return "character.book.closed"
        case .permissions: return "lock.shield"
        case .about: return "info.circle"
        }
    }

    /// The pane above this one in the sidebar, or this one when it is the first.
    var previous: SettingsPane {
        let panes = Self.allCases
        let index = panes.firstIndex(of: self)!
        return panes[max(index - 1, 0)]
    }

    /// The pane below this one in the sidebar, or this one when it is the last.
    var next: SettingsPane {
        let panes = Self.allCases
        let index = panes.firstIndex(of: self)!
        return panes[min(index + 1, panes.count - 1)]
    }
}
