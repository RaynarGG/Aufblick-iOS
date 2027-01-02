import Foundation

/// Waddle's stickers for WhatsApp, in the order of the pack. The artwork, the order and the emojis are those of the Android app.
///
/// They are only for chats. Aufblick itself still shows no tired or dizzy Waddle anywhere else.
public enum Sticker: String, CaseIterable, Sendable {
    case waving, joy, excited, proud, calm, caring, explaining, wondering, astonished, shy, calculating, scrolling, dizzy

    public var file: String { "\(rawValue).webp" }

    /// Under these, WhatsApp finds the sticker.
    public var emojis: [String] {
        switch self {
        case .waving: ["👋", "😊"]
        case .joy: ["🥳", "🎉"]
        case .excited: ["🤩", "😍"]
        case .proud: ["⭐", "🏆"]
        case .calm: ["🙂", "😌"]
        case .caring: ["❤️", "🤗"]
        case .explaining: ["☝️", "💡"]
        case .wondering: ["🤔"]
        case .astonished: ["😲", "😮"]
        case .shy: ["🙈", "😊"]
        case .calculating: ["🧮", "🤓"]
        case .scrolling: ["📱", "😴"]
        case .dizzy: ["😵‍💫", "🌀"]
        }
    }

    /// What VoiceOver says in WhatsApp, to everyone who gets the sticker. WhatsApp wants US English, in the present tense and
    /// without emoji, so this isn't in the string catalog.
    public var accessibilityText: String {
        switch self {
        case .waving: "Happy to see you, a penguin in an orange scarf raises both wings to say hello."
        case .joy: "Full of joy, a penguin in an orange scarf jumps with both wings in the air and sparkles all around."
        case .excited: "Excited, a penguin in an orange scarf holds its cheeks, with wide, shining eyes."
        case .proud: "Proud, a penguin in an orange scarf holds up a golden star and a drawing of a little bird."
        case .calm: "Calm and friendly, a penguin in an orange scarf stands still and smiles."
        case .caring: "Caring, a penguin in an orange scarf holds a wing to its chest, next to a small orange heart."
        case .explaining: "Explaining something, a penguin in an orange scarf points up with one wing and smiles."
        case .wondering: "Wondering, a penguin in an orange scarf tilts its head and raises an eyebrow."
        case .astonished: "Astonished, a penguin in an orange scarf stares with its beak wide open, below a question mark."
        case .shy: "Shy, a penguin hides its beak in its orange scarf and looks to the side."
        case .calculating: "Doing the math, a penguin in an orange scarf holds an abacus and looks up at a plus, a minus, and an equals sign."
        case .scrolling: "Tired, a penguin in an orange scarf sits and stares at a glowing phone."
        case .dizzy: "Dizzy, a penguin in an orange scarf sits down with spirals for eyes and its tongue out."
        }
    }

    /// The stickers in rows of these lengths, again and again until all have a place.
    public static func rows(of lengths: [Int]) -> [[Sticker]] {
        var rows: [[Sticker]] = [], rest = allCases[...]
        while !rest.isEmpty {
            let length = max(1, lengths.isEmpty ? allCases.count : lengths[rows.count % lengths.count])
            rows.append(Array(rest.prefix(length)))
            rest = rest.dropFirst(length)
        }
        return rows
    }
}
