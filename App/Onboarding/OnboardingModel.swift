import AufblickCore
import Foundation
import Observation

/// Whether someone sees the introduction, and on which page. Saved with every step, so it goes on there after the app was
/// closed.
@Observable
final class OnboardingModel {
    private var state: Onboarding
    private let store: OnboardingStore

    /// Has to exist before the other models, because they leave traces that tell earlier users from new ones.
    init(store: OnboardingStore, files: [URL]) {
        self.store = store
        state = store.begin(files: files)
    }

    var isDone: Bool { state.isDone }
    var path: [Onboarding.Page] {
        get { state.path }
        set { change { $0.path = newValue } }
    }

    func goOn(from page: Onboarding.Page) { change { $0.goOn(from: page) } }
    func finish() { change { $0.finish() } }
    func protectedAppsChanged(count: Int) { change { $0.protectedAppsChanged(count: count) } }

    private func change(_ update: (inout Onboarding) -> Void) {
        var next = state
        update(&next)
        guard next != state else { return }
        state = next
        store.save(next)
    }
}

extension OnboardingModel {
    static func live() -> OnboardingModel {
        #if DEBUG
        if DebugScene.fromLaunchArguments != nil { return DebugScene.makeOnboarding() }
        #endif
        return OnboardingModel(
            store: OnboardingStore(defaults: AppGroup.defaults),
            files: ([ToDoStore.file()] + UserFile.allCases.map { $0.url() }).compactMap(\.self))
    }
}
