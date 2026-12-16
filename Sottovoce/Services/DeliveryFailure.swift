import Foundation

/// Why a transcription was kept back from the focused application. The text stays as the
/// session's last transcription, which the popover offers to copy under Last transcription.
enum DeliveryFailure: LocalizedError, Equatable, Sendable {
    /// The pasteboard refused the text, so Command-V would have pasted something else.
    case clipboardRefused
    /// Another writer replaced the pasteboard between the copy and Command-V.
    case clipboardChanged
    /// The frontmost application or its focused element changed after the recording stopped.
    case destinationChanged

    /// What happened, as the short error the popover, the indicator and the session's `errorMessage` show.
    var errorDescription: String? {
        switch self {
        case .clipboardRefused: "The clipboard refused the text"
        case .clipboardChanged: "The clipboard changed before pasting"
        case .destinationChanged: "Focus moved before the text arrived"
        }
    }
}
