import AufblickCore
import Foundation

extension Sticker {
    /// For VoiceOver on our page. The texts that go to WhatsApp are in the core, in US English.
    var title: LocalizedStringResource {
        switch self {
        case .waving: .stickersWaving
        case .joy: .stickersJoy
        case .excited: .stickersExcited
        case .proud: .stickersProud
        case .calm: .stickersCalm
        case .caring: .stickersCaring
        case .explaining: .stickersExplaining
        case .wondering: .stickersWondering
        case .astonished: .stickersAstonished
        case .shy: .stickersShy
        case .calculating: .stickersCalculating
        case .scrolling: .stickersScrolling
        case .dizzy: .stickersDizzy
        }
    }
}

extension WayToWhatsApp {
    /// Begins with an "if", because Aufblick doesn't know whether WhatsApp is protected.
    var hint: LocalizedStringResource {
        switch self {
        case .session: .stickersFirstSession
        case .goOn: .stickersFirstGoOn
        case .sessionFrom(let time): .stickersFirstSessionFrom(time: time.formatted(date: .omitted, time: .shortened))
        case .sessionTomorrow: .stickersFirstSessionTomorrow
        }
    }
}
