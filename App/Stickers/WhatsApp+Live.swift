import AufblickCore
import UIKit

extension WhatsApp {
    static var live: WhatsApp {
        #if DEBUG
        if let stand = DebugWhatsApp.fromLaunchArguments { return stand.whatsApp }
        #endif
        return WhatsApp(
            isInstalled: { url.map { UIApplication.shared.canOpenURL($0) } ?? false }, copy: putOnPasteboard,
            open: {
                guard let url else { return false }
                return await UIApplication.shared.open(url)
            })
    }

    /// Only on this iPhone and only for a minute.
    static func putOnPasteboard(_ pack: Data) {
        UIPasteboard.general.setItems(
            [[pasteboardType: pack]],
            options: [.localOnly: true, .expirationDate: Date.now.addingTimeInterval(pasteboardLifetime)])
    }
}
