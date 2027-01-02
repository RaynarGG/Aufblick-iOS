import Foundation

/// Format and size of a picture, from its first bytes. That works without UIKit, so the real files are checked on Linux too.
struct ImageHeader: Equatable {
    enum Format { case png, webP }

    let format: Format
    let width: Int
    let height: Int
    let isAnimated: Bool

    init(format: Format, width: Int, height: Int, isAnimated: Bool) {
        self.format = format
        self.width = width
        self.height = height
        self.isAnimated = isAnimated
    }

    /// `nil` for everything else, also for a PNG that Xcode has optimized and a WebP without transparency.
    init?(_ data: Data) {
        let bytes = Array(data.prefix(30))
        func text(_ range: Range<Int>) -> String { String(decoding: bytes[range], as: UTF8.self) }
        guard bytes.count == 30 else { return nil }
        if bytes.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]), text(12..<16) == "IHDR" {
            func number(at start: Int) -> Int { bytes[start..<start + 4].reduce(0) { $0 << 8 | Int($1) } }
            self.init(format: .png, width: number(at: 16), height: number(at: 20), isAnimated: false)
        } else if text(0..<4) == "RIFF", text(8..<16) == "WEBPVP8X", bytes[20] & 0x10 != 0 {
            func number(at start: Int) -> Int { Int(bytes[start]) | Int(bytes[start + 1]) << 8 | Int(bytes[start + 2]) << 16 }
            self.init(
                format: .webP, width: number(at: 24) + 1, height: number(at: 27) + 1, isAnimated: bytes[20] & 0x02 != 0)
        } else {
            return nil
        }
    }
}
