import AufblickCore
import SwiftUI

/// Waddle's stickers and the way to WhatsApp.
///
/// Nobody tells us whether someone keeps them there, so the page never says so.
struct StickersPage: View {
    /// `nil` if nothing stands in the way of a protected WhatsApp.
    let way: WayToWhatsApp?
    var whatsApp = WhatsApp.live

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.displayScale) private var displayScale
    @State private var pictures: [Sticker: CGImage] = [:]
    /// Until it's known, the page says nothing about it.
    @State private var isInstalled: Bool?
    @State private var hasFailed = false
    @State private var isAdding = false

    private static let margin: CGFloat = 16, inset: CGFloat = 12, gap: CGFloat = 4

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                stickers
                switch isInstalled {
                case nil: EmptyView()
                case true?: wayToWhatsApp
                case false?: note(.stickersMissing, identifier: "stickersMissing")
                }
            }
            .padding(Self.margin)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(Text(.stickersTitle))
        .navigationBarTitleDisplayMode(.inline)
        // Someone may have installed it meanwhile.
        .onChange(of: scenePhase, initial: true) { isInstalled = whatsApp.isInstalled() }
        // As large as they get on any iPhone, in every layout.
        .task { pictures = await StickerFiles.pictures(upTo: Int(130 * displayScale)) }
    }

    /// Large text means that someone wants to see more, so there are fewer in a row.
    private var stickers: some View {
        let lengths = dynamicTypeSize.isAccessibilitySize ? [3, 2] : [4, 5]
        let longest = CGFloat(lengths.max() ?? 1)
        return VStack(spacing: Self.gap) {
            ForEach(Sticker.rows(of: lengths), id: \.self) { row in
                HStack(spacing: Self.gap) {
                    ForEach(row, id: \.self) { sticker in
                        picture(of: sticker)
                            .containerRelativeFrame(.horizontal) { width, _ in
                                max(0, (width - 2 * (Self.margin + Self.inset) - (longest - 1) * Self.gap) / longest)
                            }
                    }
                }
            }
        }
        .padding(Self.inset)
        .frame(maxWidth: .infinity)
        // Darker than the other cards, because the white outline belongs to the stickers and would vanish on white.
        .background(Color(.systemGray5), in: .rect(cornerRadius: 20))
    }

    /// Its room is there from the start, so nothing moves when the pictures come.
    private func picture(of sticker: Sticker) -> some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let picture = pictures[sticker] { Image(decorative: picture, scale: 1).resizable().scaledToFit() }
            }
            .accessibilityElement()
            .accessibilityLabel(Text(sticker.title))
            .accessibilityAddTraits(.isImage)
            .accessibilityIdentifier("sticker")
    }

    @ViewBuilder
    private var wayToWhatsApp: some View {
        VStack(spacing: 12) {
            note(.stickersNote, identifier: "stickersNote")
            if let way { note(way.hint, identifier: "stickersFirst") }
        }
        VStack(spacing: 12) {
            if hasFailed {
                ListNotice(.stickersFailed, identifier: "stickersFailed")
            }
            PrimaryButton(.stickersAdd, action: add).accessibilityIdentifier("addStickers")
        }
    }

    private func note(_ text: LocalizedStringResource, identifier: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(Theme.secondaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier(identifier)
    }

    private func add() {
        guard !isAdding else { return }
        isAdding = true
        hasFailed = false
        Task {
            let outcome = await whatsApp.add {
                do {
                    return try await StickerFiles.pack()
                } catch {
                    // Only if a file is missing or was changed while building. So the UI tests notice it.
                    assertionFailure("The pack is broken: \(error)")
                    throw error
                }
            }
            isAdding = false
            switch outcome {
            case .opened: break
            case .missing:
                isInstalled = false
                announce(.stickersMissing)
            case .failed:
                hasFailed = true
                announce(.stickersFailed)
            }
        }
    }
}

#if DEBUG
#Preview("Ready") { NavigationStack { StickersPage(way: .session, whatsApp: DebugWhatsApp.installed.whatsApp) } }
#Preview("Open") { NavigationStack { StickersPage(way: nil, whatsApp: DebugWhatsApp.installed.whatsApp) } }
#Preview("Without WhatsApp") { NavigationStack { StickersPage(way: nil, whatsApp: DebugWhatsApp.missing.whatsApp) } }
#endif
