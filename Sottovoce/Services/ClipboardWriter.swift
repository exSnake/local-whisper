/// Puts text on a pasteboard for the dictation paste and for the menu's copy command.
struct ClipboardWriter: Sendable {
    private let pasteboard: @Sendable () -> any WritablePasteboard

    /// `pasteboard` returns the board to write, asked on every write; the app returns the general pasteboard.
    init(pasteboard: @escaping @Sendable () -> any WritablePasteboard) {
        self.pasteboard = pasteboard
    }

    /// The board's current change count. It still equals what `write` returned while nobody else wrote the board.
    var changeCount: Int {
        pasteboard().changeCount
    }

    /// Clears every type on the board, then sets `text` as its string. Runs synchronously.
    /// Returns the board's change count after the write, or `nil` when the board refused the text.
    @discardableResult
    func write(_ text: String) -> Int? {
        let board = pasteboard()
        board.clearContents()
        guard board.setString(text, forType: .string) else { return nil }
        return board.changeCount
    }
}
