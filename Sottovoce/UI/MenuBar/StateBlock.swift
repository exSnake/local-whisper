import SwiftUI

/// The block under the header: the hint when ready, the dictation strip while dictating or failing,
/// and the session's short message under either.
struct StateBlock: View {
    let block: MenuBarStatus.Block
    let notice: String?
    let indicator: OverlayModel

    var body: some View {
        switch block {
        case .hint(let hint):
            Text(hint)
                .font(.system(size: PopoverMetrics.statusSize))
                .foregroundStyle(.secondary)
        case .recording:
            DictationStrip(content: .recording, indicator: indicator)
        case .transcribing:
            DictationStrip(content: .transcribing, indicator: indicator)
        case .error(let message):
            DictationStrip(content: .error(message), indicator: indicator)
        case .none:
            EmptyView()
        }
        if let notice {
            StatusNotice(text: notice)
        }
    }
}
