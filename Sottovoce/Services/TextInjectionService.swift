import CoreGraphics
import os.log

private let injectionLogger = Logger(subsystem: "com.exsnake.sottovoce", category: "TextInjection")

/// Injects transcribed text into the currently focused application.
actor TextInjectionService: TextInjecting {
    private static let vKeyCode: CGKeyCode = 9

    private let clipboard: ClipboardWriter
    private let keys: KeyEventPoster
    private let sleep: @Sendable (Duration) async throws -> Void

    /// `clipboard` receives the text to paste and `keys` posts each key press. `sleep` waits between
    /// copying and pasting and throws when the task is cancelled; the app uses `Task.sleep`.
    init(
        clipboard: ClipboardWriter,
        keys: KeyEventPoster = KeyEventPoster(),
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.clipboard = clipboard
        self.keys = keys
        self.sleep = sleep
    }

    /// Paste mode writes the clipboard, sleeps 100 ms, then presses Command-V for 5 ms. It throws
    /// `DeliveryFailure` and sends no key when the board refuses the text or another writer changes it during the wait,
    /// and leaves the board untouched when the destination changed before the copy.
    /// Keypress mode types each character, holding each key 2 ms and pausing 2 ms after it: characters on the US layout
    /// press their key, every other character is sent as its Unicode text. It stops before the first character sent to a
    /// changed destination.
    /// Stops with `CancellationError` as soon as the calling task is cancelled: during the sleep the clipboard
    /// keeps the text and no key is sent, and while typing it stops before the next character.
    /// A key already pressed is always released.
    func injectText(
        _ text: String,
        useSimulateKeypresses: Bool,
        isDestinationUnchanged: @escaping @Sendable () async -> Bool
    ) async throws {
        try Task.checkCancellation()
        injectionLogger.info("Injecting text (\(useSimulateKeypresses ? "keypresses" : "paste")): \(text.prefix(50))...")

        if useSimulateKeypresses {
            try await simulateKeypresses(text, isDestinationUnchanged: isDestinationUnchanged)
        } else {
            try await requireDestination(isDestinationUnchanged)
            guard let written = clipboard.write(text) else {
                throw DeliveryFailure.clipboardRefused
            }
            injectionLogger.info("Text copied to clipboard")
            try await sleep(.milliseconds(100))
            try Task.checkCancellation()
            try await requireDestination(isDestinationUnchanged)
            guard clipboard.changeCount == written else {
                throw DeliveryFailure.clipboardChanged
            }
            simulatePaste()
            injectionLogger.info("Paste command sent")
        }
    }

    private func requireDestination(_ isDestinationUnchanged: @Sendable () async -> Bool) async throws {
        guard await isDestinationUnchanged() else {
            throw DeliveryFailure.destinationChanged
        }
    }

    private func simulatePaste() {
        let source = CGEventSource(stateID: .combinedSessionState)
        do {
            try keys.press(Self.vKeyCode, flags: .maskCommand, source: source, hold: .milliseconds(5))
            injectionLogger.info("Cmd+V keystroke posted")
        } catch {
            switch error {
            case .keyDown: injectionLogger.error("Failed to create keyDown event")
            case .keyUp: injectionLogger.error("Failed to create keyUp event")
            }
        }
    }

    private func simulateKeypresses(
        _ text: String,
        isDestinationUnchanged: @Sendable () async -> Bool
    ) async throws {
        let source = CGEventSource(stateID: .combinedSessionState)

        for char in text {
            try Task.checkCancellation()
            try await requireDestination(isDestinationUnchanged)
            do {
                try type(char, source: source)
            } catch {
                switch error {
                case .keyDown: injectionLogger.error("Failed to create keyDown for char: \(char)")
                case .keyUp: injectionLogger.error("Failed to create keyUp for char: \(char)")
                }
            }
        }

        injectionLogger.info("Simulated \(text.count) keypresses")
    }

    private func type(_ character: Character, source: CGEventSource?) throws(KeyEventPoster.ConstructionFailure) {
        guard let (keyCode, needsShift) = USKeyMap.key(for: character) else {
            try keys.type(character, source: source, hold: .milliseconds(2), settle: .milliseconds(2))
            return
        }
        try keys.press(
            keyCode,
            flags: needsShift ? .maskShift : nil,
            source: source,
            hold: .milliseconds(2),
            settle: .milliseconds(2)
        )
    }
}
