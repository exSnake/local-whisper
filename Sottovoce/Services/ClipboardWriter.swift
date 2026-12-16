/// Puts text on a pasteboard for the dictation paste and for the menu's copy command.
struct ClipboardWriter: Sendable {
    private let pasteboard: @Sendable () -> any WritablePasteboard

    /// `pasteboard` returns the board to write, asked on every write; the app returns the general pasteboard.
    init(pasteboard: @escaping @Sendable () -> any WritablePasteboard) {
        self.pasteboard = pasteboard
    }

    /// Clears every type on the board, then sets `text` as its string. Runs synchronously and ignores a failed write.
    func write(_ text: String) {
        let board = pasteboard()
        board.clearContents()
        _ = board.setString(text, forType: .string)
    }
}
