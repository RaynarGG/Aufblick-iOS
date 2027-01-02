import AufblickCore
import Foundation
import ImageIO

/// The files of the stickers. Only their page reads them, and never on the main thread: 13 pictures would hold up its opening.
nonisolated enum StickerFiles {
    private static func read(_ file: String) throws -> Data {
        guard let url = Bundle.main.url(forResource: file, withExtension: nil, subdirectory: "Stickers") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try Data(contentsOf: url)
    }

    /// Everything that WhatsApp gets.
    @concurrent static func pack() async throws -> Data {
        try StickerPack.waddle(file: read).json()
    }

    /// Already drawn and no larger than needed, so that showing them costs nothing.
    @concurrent static func pictures(upTo pixels: Int) async -> [Sticker: CGImage] {
        var pictures: [Sticker: CGImage] = [:]
        for sticker in Sticker.allCases {
            guard let data = try? read(sticker.file), let source = CGImageSourceCreateWithData(data as CFData, nil) else { continue }
            pictures[sticker] = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: pixels,
            ] as CFDictionary)
        }
        return pictures
    }
}
