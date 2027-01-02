import Foundation
import Testing
@testable import AufblickCore

private let repository = URL(filePath: #filePath).appending(path: "../../../../..").standardizedFileURL

/// The pictures as they lie in the app.
private func bundled(_ file: String) throws -> Data {
    try Data(contentsOf: repository.appending(path: "App/Resources/Stickers/\(file)"))
}

private func png(side: UInt8 = 96, bytes: Int = 100) -> Data {
    let header = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13]) + Data("IHDR".utf8)
    return header + Data([0, 0, 0, side, 0, 0, 0, side]) + Data(count: bytes - 24)
}

/// Like the files with transparency: the size stands in the first chunk, less one.
private func webP(width: Int = 512, height: Int = 512, flags: UInt8 = 0x10, bytes: Int = 100) -> Data {
    func three(_ value: Int) -> [UInt8] { [UInt8(value & 0xFF), UInt8(value >> 8 & 0xFF), 0] }
    let header = Data("RIFF".utf8) + Data(count: 4) + Data("WEBPVP8X".utf8)
    let size: [UInt8] = [10, 0, 0, 0, flags, 0, 0, 0] + three(width - 1) + three(height - 1)
    return header + size + Data(count: bytes - 30)
}

private func item(image: Data = webP(), emojis: [String] = ["👋"], text: String = "A penguin waves.") -> StickerPack.Item {
    StickerPack.Item(image: image, emojis: emojis, accessibilityText: text)
}

private func pack(
    identifier: String = "id", name: String = "Name", publisher: String = "Publisher", tray: Data = png(),
    items: [StickerPack.Item] = [item(), item(), item()]
) throws -> StickerPack {
    try StickerPack(identifier: identifier, name: name, publisher: publisher, tray: tray, items: items)
}

/// What WhatsApp accepts: https://github.com/WhatsApp/stickers/blob/main/iOS/README.md
@Suite struct StickerPackTests {
    @Test func theJSONHasExactlyTheKeysThatWhatsAppReads() throws {
        let picture = webP(bytes: 50), tray = png(bytes: 60)
        let sent = try pack(tray: tray, items: [item(image: picture, emojis: ["👋", "😊"], text: "First"), item(), item()]).json()
        let json = try #require(JSONSerialization.jsonObject(with: sent) as? [String: Any])
        #expect(Set(json.keys) == ["identifier", "name", "publisher", "tray_image", "stickers"])
        #expect(json["identifier"] as? String == "id")
        #expect(json["name"] as? String == "Name")
        #expect(json["publisher"] as? String == "Publisher")
        #expect(json["tray_image"] as? String == tray.base64EncodedString())
        let stickers = try #require(json["stickers"] as? [[String: Any]])
        #expect(stickers.count == 3)
        #expect(Set(stickers[0].keys) == ["image_data", "emojis", "accessibility_text"])
        #expect(stickers[0]["image_data"] as? String == picture.base64EncodedString())
        #expect(stickers[0]["emojis"] as? [String] == ["👋", "😊"])
        #expect(stickers[0]["accessibility_text"] as? String == "First")
    }

    /// The code of WhatsApp drops this invisible character before it sends an emoji.
    @Test func emojisGoWithoutTheirVariationSelector() throws {
        let sent = try pack(items: [item(emojis: ["❤️", "☝️", "😵‍💫"]), item(), item()]).json()
        let json = try #require(JSONSerialization.jsonObject(with: sent) as? [String: Any])
        let emojis = try #require((json["stickers"] as? [[String: Any]])?.first?["emojis"] as? [String])
        #expect(emojis.map { Array($0.unicodeScalars.map(\.value)) } == [[0x2764], [0x261D], [0x1F635, 0x200D, 0x1F4AB]])
    }

    @Test func threeToThirtyStickers() throws {
        for count in [3, 30] { _ = try pack(items: Array(repeating: item(), count: count)) }
        for count in [0, 2, 31] {
            #expect(throws: StickerPack.Problem.count) { try pack(items: Array(repeating: item(), count: count)) }
        }
    }

    @Test func atMostThreeEmojis() throws {
        _ = try pack(items: [item(emojis: ["1", "2", "3"]), item(emojis: []), item()])
        #expect(throws: StickerPack.Problem.emojis) { try pack(items: [item(emojis: ["1", "2", "3", "4"]), item(), item()]) }
    }

    @Test func textsHaveALimit() throws {
        _ = try pack(items: [item(text: String(repeating: "a", count: 125)), item(), item()])
        #expect(throws: StickerPack.Problem.text) {
            try pack(items: [item(text: String(repeating: "a", count: 126)), item(), item()])
        }
        _ = try pack(name: String(repeating: "a", count: 127))
        #expect(throws: StickerPack.Problem.text) { try pack(name: String(repeating: "a", count: 128)) }
        #expect(throws: StickerPack.Problem.text) { try pack(identifier: "") }
        #expect(throws: StickerPack.Problem.text) { try pack(publisher: "") }
    }

    @Test func picturesHaveAFormatASizeAndALimit() throws {
        _ = try pack(items: [item(image: webP(bytes: 100 * 1024)), item(), item()])
        for wrong in [
            webP(bytes: 100 * 1024 + 1), webP(width: 511), webP(height: 513), png(), Data(), Data("RIFF".utf8),
            webP(flags: 0x12), // Moves.
            webP(flags: 0), // Isn't transparent.
        ] {
            #expect(throws: StickerPack.Problem.image) { try pack(items: [item(), item(image: wrong), item()]) }
        }
        _ = try pack(tray: png(bytes: 50 * 1024))
        for wrong in [png(bytes: 50 * 1024 + 1), png(side: 95), webP(width: 96, height: 96), Data()] {
            #expect(throws: StickerPack.Problem.image) { try pack(tray: wrong) }
        }
    }

    /// Data from the middle of something else doesn't begin at 0.
    @Test func aSliceIsReadLikeTheWhole() throws {
        let slice = (Data([1, 2, 3]) + webP()).dropFirst(3)
        #expect(ImageHeader(slice) == ImageHeader(webP()))
    }
}

/// The pack of Waddle with the real files, which go into the app as they are.
@Suite struct WaddleStickerTests {
    @Test func theRealPackIsComplete() throws {
        let sent = try StickerPack.waddle(file: bundled).json()
        let json = try #require(JSONSerialization.jsonObject(with: sent) as? [String: Any])
        #expect(json["name"] as? String == "Waddle")
        #expect(json["publisher"] as? String == "Aufblick")
        // Permanent: with another one, WhatsApp would take it for another pack.
        #expect(json["identifier"] as? String == "com.raynar.aufblick.waddle")
        let stickers = try #require(json["stickers"] as? [[String: Any]])
        #expect(stickers.count == 13)
        for (sent, sticker) in zip(stickers, Sticker.allCases) {
            let picture = try bundled(sticker.file).base64EncodedString()
            #expect(sent["image_data"] as? String == picture)
            #expect(sent["accessibility_text"] as? String == sticker.accessibilityText)
        }
    }

    @Test(arguments: Sticker.allCases) func everyFileIsAStickerForWhatsApp(sticker: Sticker) throws {
        let data = try bundled(sticker.file)
        #expect(ImageHeader(data) == ImageHeader(format: .webP, width: 512, height: 512, isAnimated: false))
        #expect(data.count <= 100 * 1024)
    }

    @Test func thePictureOfThePack() throws {
        let data = try bundled(StickerPack.trayFile)
        #expect(ImageHeader(data) == ImageHeader(format: .png, width: 96, height: 96, isAnimated: false))
        #expect(data.count <= 50 * 1024)
    }

    @Test func nothingElseLiesThere() throws {
        let files = try FileManager.default.contentsOfDirectory(
            atPath: repository.appending(path: "App/Resources/Stickers").path(percentEncoded: false))
        #expect(Set(files.filter { !$0.hasPrefix(".") }) == Set(Sticker.allCases.map(\.file) + [StickerPack.trayFile]))
    }

    @Test(arguments: Sticker.allCases) func everyStickerIsDescribed(sticker: Sticker) {
        let text = sticker.accessibilityText
        #expect((20...125).contains(text.count))
        #expect(text.hasSuffix("."))
        #expect(text.allSatisfy { $0.isASCII }, "No emoji")
        #expect((1...3).contains(sticker.emojis.count))
        #expect(sticker.emojis.allSatisfy { $0.count == 1 }, "One each")
    }

    /// In the order of Android.
    @Test func theOrder() {
        #expect(Sticker.allCases.map(\.rawValue) == [
            "waving", "joy", "excited", "proud", "calm", "caring", "explaining", "wondering", "astonished", "shy",
            "calculating", "scrolling", "dizzy",
        ])
        #expect(Sticker.allCases.flatMap(\.emojis).joined() == "👋😊🥳🎉🤩😍⭐🏆🙂😌❤️🤗☝️💡🤔😲😮🙈😊🧮🤓📱😴😵‍💫🌀")
    }

    @Test func rowsOnThePage() {
        #expect(Sticker.rows(of: [4, 5]).map(\.count) == [4, 5, 4])
        #expect(Sticker.rows(of: [3, 2]).map(\.count) == [3, 2, 3, 2, 3])
        #expect(Sticker.rows(of: [6]).map(\.count) == [6, 6, 1])
        #expect(Sticker.rows(of: [3, 2]).flatMap(\.self) == Sticker.allCases)
    }
}

/// What a tap on "Add to WhatsApp" does.
@MainActor @Suite struct WhatsAppTests {
    private final class Log { var events: [String] = [] }

    private func add(isInstalled: Bool = true, opens: Bool = true, pack: Data? = Data("pack".utf8)) async -> (WhatsApp.Outcome, [String]) {
        let log = Log()
        let whatsApp = WhatsApp(
            isInstalled: { isInstalled }, copy: { log.events.append("copy \(String(decoding: $0, as: UTF8.self))") },
            open: { log.events.append("open"); return opens })
        let outcome = await whatsApp.add { guard let pack else { throw StickerPack.Problem.image }; return pack }
        return (outcome, log.events)
    }

    @Test func thePackIsThereBeforeWhatsAppOpens() async {
        let (outcome, events) = await add()
        #expect(outcome == .opened)
        #expect(events == ["copy pack", "open"])
    }

    /// What someone copied themselves stays.
    @Test func withoutWhatsAppThePasteboardIsLeftAlone() async {
        let (outcome, events) = await add(isInstalled: false)
        #expect(outcome == .missing)
        #expect(events.isEmpty)
    }

    @Test func iOSMayRefuse() async {
        #expect(await add(opens: false).0 == .failed)
    }

    @Test func aBrokenPackIsNeverSent() async {
        let (outcome, events) = await add(pack: nil)
        #expect(outcome == .failed)
        #expect(events.isEmpty)
    }

    @Test func theAddress() throws {
        #expect(WhatsApp.address == "whatsapp://stickerPack")
        #expect(WhatsApp.url?.scheme == "whatsapp")
        #expect(WhatsApp.pasteboardType == "net.whatsapp.third-party.sticker-pack")
        #expect(WhatsApp.pasteboardLifetime == 60)
        // Without it, iOS always says that WhatsApp is missing.
        let project = try String(contentsOf: repository.appending(path: "project.yml"), encoding: .utf8)
        #expect(project.contains("LSApplicationQueriesSchemes: [whatsapp]"))
    }
}

/// A protected WhatsApp only opens while the protected apps are open.
@Suite struct WayToWhatsAppTests {
    private let end = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func withClosedAppsItSaysHowTheyOpen() {
        #expect(WayToWhatsApp(status: .ready(remainingMinutes: 5), isProtecting: true) == .session)
        #expect(WayToWhatsApp(status: .reminder, isProtecting: true) == .goOn)
        #expect(WayToWhatsApp(status: .pause(until: end), isProtecting: true) == .sessionFrom(end))
        #expect(WayToWhatsApp(status: .limitReached(resetsAt: end), isProtecting: true) == .sessionTomorrow)
    }

    @Test func nothingStandsInTheWayOfOpenApps() {
        for status in [BlockingStatus.session(until: end), .emergency(until: end), .untilReminder(end)] {
            #expect(WayToWhatsApp(status: status, isProtecting: true) == nil)
        }
    }

    @Test func withoutProtectedAppsNothingIsClosed() {
        for status in [BlockingStatus.ready(remainingMinutes: 5), .reminder, .pause(until: end), .limitReached(resetsAt: end)] {
            #expect(WayToWhatsApp(status: status, isProtecting: false) == nil)
        }
    }
}
