/// A transcription language offered in the Model pane.
struct LanguageChoice: Identifiable, Hashable {
    /// The code saved in the settings; empty for automatic detection.
    let code: String
    let name: String

    var id: String { code }

    /// Automatic detection.
    static let detect = LanguageChoice(code: "", name: "Detect automatically")

    /// The languages after English and automatic detection, in menu order.
    static let others: [LanguageChoice] = [
        LanguageChoice(code: "zh", name: "Chinese"),
        LanguageChoice(code: "es", name: "Spanish"),
        LanguageChoice(code: "fr", name: "French"),
        LanguageChoice(code: "de", name: "German"),
        LanguageChoice(code: "it", name: "Italian"),
        LanguageChoice(code: "ja", name: "Japanese"),
        LanguageChoice(code: "ko", name: "Korean"),
    ]

    static let english = LanguageChoice(code: "en", name: "English")
}
