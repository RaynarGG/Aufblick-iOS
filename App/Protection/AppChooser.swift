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

    func body(content: Content) -> some View {
        content
            .onChange(of: isRequested) { _, isRequested in
                if isRequested { choose() }
            }
            .familyActivityPicker(isPresented: $isChoosing, selection: $draft)
            .onChange(of: isChoosing) { _, isOpen in
                if !isOpen { save() }
            }
            .onChange(of: draft) {
                // Apple doesn't say whether the picker writes the choice before or after it closes.
                if !isChoosing { save() }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { isChoosing = false }
            }
            .alert(Text(.setupFailedTitle), isPresented: $authorizationFailed) {
            } message: {
                Text(.setupFailedMessage)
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
            if let choice = DebugPicker.choice {
                draft = choice
                return save()
            }
            #endif
            draft = blocking.protection.selection
            isChoosing = true
        }
    }

    private func save() {
        blocking.chooseApps(draft)
        draft = blocking.protection.selection
        // Leaving the app closes the picker, too, but nobody has checked anything then.
        if scenePhase != .background { blocking.protection.choiceIsChecked() }
    }
}
