import AufblickCore
import FamilyControls
import SwiftUI

extension View {
    /// Lets someone choose the protected apps as soon as `isRequested` turns true. The introduction, Today and the settings share it.
    /// Belongs on a view that stays, because choosing the first apps ends the introduction.
    func appChooser(isRequested: Binding<Bool>, blocking: BlockingModel) -> some View {
        modifier(AppChooser(isRequested: isRequested, blocking: blocking))
    }
}

/// Asks for the permission if it's missing, then shows Apple's picker.
private struct AppChooser: ViewModifier {
    @Binding var isRequested: Bool
    let blocking: BlockingModel

    @Environment(\.scenePhase) private var scenePhase
    @State private var isChoosing = false
    /// What the picker shows. It's saved when the picker closes.
    @State private var draft = FamilyActivitySelection()
    @State private var authorizationFailed = false
    /// Why the choice wasn't saved. Stays while the alert closes, or its text would change on the way.
    @State private var tooMany = TooManyApps.chosen
    @State private var hasTooMany = false

    func body(content: Content) -> some View {
        content
            .onChange(of: isRequested) { _, isRequested in
                if isRequested { choose() }
            }
            .familyActivityPicker(isPresented: $isChoosing, selection: $draft)
            .onChange(of: isChoosing) { _, isOpen in
                guard !isOpen else { return }
                #if DEBUG
                if let choice = DebugPicker.choice { draft.applicationTokens.formUnion(choice.applicationTokens) }
                #endif
                save()
            }
            .onChange(of: draft) {
                // Apple doesn't say whether the picker writes the choice before or after it closes.
                if !isChoosing { save() }
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .background else { return }
                isChoosing = false
                // Whoever comes back from the shield shouldn't land in an old question.
                hasTooMany = false
            }
            .alert(Text(.setupFailedTitle), isPresented: $authorizationFailed) {
            } message: {
                Text(.setupFailedMessage)
            }
            .alert(Text(.setupTooManyTitle), isPresented: $hasTooMany) {
                // The picker still shows everything that was just ticked.
                Button(.setupTooManyBack) { isChoosing = true }
                Button(.pickerCancel, role: .cancel) {}
            } message: {
                Text(tooManyMessage)
            }
    }

    private func choose() {
        isRequested = false
        Task {
            do {
                if !blocking.protection.isAuthorized { try await blocking.protection.authorize() }
            } catch {
                authorizationFailed = true
                return
            }
            // Whoever withdraws the permission during a break and gives it back is still on that break. So the apps close
            // first, as far as the old choice still works. The new one can only add to it until the break is over.
            blocking.closeIfDue()
            guard blocking.canChooseApps(at: .now) else { return }
            #if DEBUG
            if let choice = DebugPicker.choice, !DebugPicker.opensPicker {
                draft = choice
                return save()
            }
            #endif
            draft = blocking.protection.selection
            isChoosing = true
        }
    }

    private func save() {
        // Leaving the app closes the picker, too, but nobody has confirmed or checked anything then.
        let isLeaving = scenePhase == .background
        do {
            try blocking.chooseApps(draft)
            draft = blocking.protection.selection
            hasTooMany = false
            if !isLeaving { blocking.protection.choiceIsChecked() }
        } catch {
            tooMany = error
            hasTooMany = !isLeaving
        }
    }

    private var tooManyMessage: LocalizedStringResource {
        let limit = shieldLimit.formatted()
        return switch tooMany {
        case .chosen: .setupTooManyMessage(limit: limit)
        case .withEarlierOnes: .setupTooManyWithEarlier(limit: limit)
        }
    }
}
