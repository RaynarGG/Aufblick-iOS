import FamilyControls
import SwiftUI

extension View {
    /// Lets someone choose the protected apps as soon as `isRequested` turns true. The setup and the settings share it.
    /// Belongs on a view that stays, because the picker saves every tap and the first one already ends the setup.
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
    @State private var authorizationFailed = false

    func body(content: Content) -> some View {
        content
            .onChange(of: isRequested) { _, isRequested in
                if isRequested { choose() }
            }
            .familyActivityPicker(isPresented: $isChoosing, selection: Bindable(blocking.protection).selection)
            .onChange(of: isChoosing) { _, isOpen in
                // The picker writes every tap. The shield only needs the final choice.
                if !isOpen { blocking.refresh() }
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
            // Whoever withdraws the permission during a break and gives it back is still on that break.
            if blocking.canChooseApps(at: .now) { isChoosing = true } else { blocking.refresh() }
        }
    }
}
