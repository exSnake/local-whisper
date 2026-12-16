import Foundation

/// Why a transcription was kept back from the focused application. The text stays as the
/// session's last transcription, so the user can still copy it from the menu.
enum DeliveryFailure: LocalizedError, Equatable, Sendable {
    /// The pasteboard refused the text, so Command-V would have pasted something else.
    case clipboardRefused
    /// Another writer replaced the pasteboard between the copy and Command-V.
    case clipboardChanged
    /// The frontmost application or its focused element changed after the recording stopped.
    case destinationChanged

    var errorDescription: String? {
        switch self {
        case .clipboardRefused: "The clipboard refused the text. Copy it from the menu."
        case .clipboardChanged: "The clipboard changed before pasting. Copy the text from the menu."
        case .destinationChanged: "Focus moved before delivery. Copy the text from the menu."
        }
    }
}
