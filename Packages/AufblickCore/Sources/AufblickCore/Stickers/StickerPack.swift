import Foundation

/// A pack of stickers as WhatsApp takes it. One that breaks a rule of WhatsApp can't be made, because WhatsApp would turn it
/// down without telling Aufblick.
///
/// The rules: https://github.com/WhatsApp/stickers/blob/main/iOS/README.md
public struct StickerPack: Sendable {
    public struct Item: Sendable {
        let image: Data
        let emojis: [String]
        let accessibilityText: String
    }

    public enum Problem: Error { case count, text, emojis, image }

    private let content: Content

    init(identifier: String, name: String, publisher: String, tray: Data, items: [Item]) throws(Problem) {
        guard (3...30).contains(items.count) else { throw .count }
        guard [identifier, name, publisher].allSatisfy({ (1...127).contains($0.count) }),
              items.allSatisfy({ $0.accessibilityText.count <= 125 }) else { throw .text }
        guard items.allSatisfy({ $0.emojis.count <= 3 }) else { throw .emojis }
        guard Self.fits(tray, .png, side: 96, kilobytes: 50),
              items.allSatisfy({ Self.fits($0.image, .webP, side: 512, kilobytes: 100) }) else { throw .image }
        content = Content(
            identifier: identifier, name: name, publisher: publisher, trayImage: tray, stickers: items.map(Content.Sticker.init))
    }

    private static func fits(_ image: Data, _ format: ImageHeader.Format, side: Int, kilobytes: Int) -> Bool {
        image.count <= kilobytes * 1024
            && ImageHeader(image) == ImageHeader(format: format, width: side, height: side, isAnimated: false)
    }

    /// What goes on the pasteboard.
    public func json() throws -> Data { try JSONEncoder().encode(content) }
}

extension StickerPack {
    public static let trayFile = "tray.png"

    /// The one pack there is.
    ///
    /// - Parameter file: Reads a file of the pack by its name.
    public static func waddle(file: (String) throws -> Data) throws -> StickerPack {
        try StickerPack(
            // Never change it: WhatsApp knows the pack by it.
            identifier: "com.raynar.aufblick.waddle", name: "Waddle", publisher: "Aufblick", tray: file(trayFile),
            items: Sticker.allCases.map {
                Item(image: try file($0.file), emojis: $0.emojis, accessibilityText: $0.accessibilityText)
            })
    }
}

/// The names of the keys are WhatsApp's. `Data` is written as base64, as WhatsApp wants it.
private struct Content: Encodable {
    struct Sticker: Encodable {
        let imageData: Data
        let emojis: [String]
        let accessibilityText: String

        init(_ item: StickerPack.Item) {
            imageData = item.image
            accessibilityText = item.accessibilityText
            // As in the code of WhatsApp: without the invisible character that only asks for the colorful version.
            emojis = item.emojis.map { String(String.UnicodeScalarView($0.unicodeScalars.filter { $0.value != 0xFE0F })) }
        }

        enum CodingKeys: String, CodingKey {
            case imageData = "image_data", emojis, accessibilityText = "accessibility_text"
        }
    }

    let identifier: String
    let name: String
    let publisher: String
    let trayImage: Data
    let stickers: [Sticker]

    enum CodingKeys: String, CodingKey {
        case identifier, name, publisher, trayImage = "tray_image", stickers
    }
}
