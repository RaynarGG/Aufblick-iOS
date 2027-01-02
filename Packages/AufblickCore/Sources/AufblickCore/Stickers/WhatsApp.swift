import Foundation

/// Hands a pack of stickers to WhatsApp: it lies on the pasteboard for a minute, and WhatsApp picks it up when it opens.
///
/// Whether someone keeps the stickers there, nobody tells us.
@MainActor public struct WhatsApp {
    public enum Outcome: Sendable { case opened, missing, failed }

    nonisolated static let address = "whatsapp://stickerPack"
    nonisolated public static var url: URL? { URL(string: address) }
    nonisolated public static let pasteboardType = "net.whatsapp.third-party.sticker-pack"
    nonisolated public static let pasteboardLifetime: TimeInterval = 60

    public let isInstalled: () -> Bool
    private let copy: (Data) -> Void
    private let open: () async -> Bool

    public init(isInstalled: @escaping () -> Bool, copy: @escaping (Data) -> Void, open: @escaping () async -> Bool) {
        self.isInstalled = isInstalled
        self.copy = copy
        self.open = open
    }

    /// Only after a tap, because the pack replaces what was on the pasteboard. Without WhatsApp, that stays.
    public func add(_ pack: () async throws -> Data) async -> Outcome {
        guard isInstalled() else { return .missing }
        guard let pack = try? await pack() else { return .failed }
        copy(pack)
        return await open() ? .opened : .failed
    }
}

/// How a protected WhatsApp opens, as long as the protected apps are closed. Otherwise the shield would appear instead, and the
/// pack would be gone after a minute.
///
/// Aufblick doesn't know which apps are protected, so this always goes with an "if".
public enum WayToWhatsApp: Equatable, Sendable {
    case session
    /// With Reminders.
    case goOn
    /// It's time for a break.
    case sessionFrom(Date)
    case sessionTomorrow

    /// `nil` if nothing stands in the way.
    public init?(status: BlockingStatus, isProtecting: Bool) {
        guard isProtecting else { return nil }
        switch status {
        case .ready: self = .session
        case .reminder: self = .goOn
        case .pause(let end): self = .sessionFrom(end)
        case .limitReached: self = .sessionTomorrow
        case .session, .emergency, .untilReminder: return nil
        }
    }
}
