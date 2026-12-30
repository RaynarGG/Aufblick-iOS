import AufblickCore
import SwiftUI

/// What someone sees on the first start: what Aufblick does, what they enjoy, and which apps to protect.
/// They can leave from every page, and nothing here is asked only once: it's all on Today and in the settings, too.
struct OnboardingView: View {
    @Bindable var onboarding: OnboardingModel
    let blocking: BlockingModel
    let today: TodayModel
    let onChooseApps: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var clockHeight: CGFloat = 0

    var body: some View {
        NavigationStack(path: $onboarding.path) {
            RulePage(state: blocking.state, clockHeight: clockHeight) { onboarding.goOn(from: .rule) }
                .toolbar { skip }
                .navigationDestination(for: Onboarding.Page.self) { page in
                    switch page {
                    case .rule: EmptyView() // Lies below all others.
                    case .interests: InterestsQuestion(model: today) { onboarding.goOn(from: .interests) }.toolbar { skip }
                    case .apps:
                        AppsQuestion(
                            isAuthorized: blocking.protection.isAuthorized, onChoose: onChooseApps, onDecline: finish)
                    }
                }
        }
        // Out here it's only the clock's area, without the navigation bar.
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { clockHeight = $0 }
    }

    private var skip: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button(.onboardingSkip, action: finish).accessibilityIdentifier("skip")
        }
    }

    private func finish() {
        withAnimation(reduceMotion ? nil : .default) { onboarding.finish() }
    }
}

/// The whole deal, with the break and the budget, before anyone agrees to it.
private struct RulePage: View {
    let state: BlockingState
    let clockHeight: CGFloat
    let onContinue: () -> Void

    @State private var clockAndBarHeight: CGFloat = 0
    @State private var heroHeight = CGFloat.infinity

    private var facts: [Fact] {
        let lengths = SessionRules.choices
        return [
            Fact(symbol: "lightbulb", title: .onboardingIdeaTitle, text: .onboardingIdeaText),
            Fact(
                symbol: "timer", title: .onboardingBreakTitle,
                text: .onboardingBreakText(
                    shortest: (lengths.first ?? 0).formatted(), longest: minutesText(lengths.last ?? 0))),
            Fact(
                symbol: "hourglass", title: .howBudgetTitle,
                text: .onboardingBudgetText(minutes: minutesText(state.dailyBudgetMinutes))),
        ]
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                HorizonHero(status: nil, state: state)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heroHeight = $0 }
                FactList(facts: facts).padding(.horizontal, 20)
            }
            .padding(.bottom, 16)
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { clockAndBarHeight = $0 }
        .modifier(ClearClock(
            status: nil, skyHeight: heroHeight, clockHeight: clockHeight, clockAndBarHeight: clockAndBarHeight))
        .onboardingPage { PrimaryButton(.onboardingContinue, action: onContinue).accessibilityIdentifier("continue") }
    }
}

/// Going on without an answer is fine.
private struct InterestsQuestion: View {
    let model: TodayModel
    let onContinue: () -> Void

    var body: some View {
        Form {
            Section {
                InterestPicker(chosen: model.interests, onToggle: model.toggle)
            } header: {
                VStack(alignment: .leading, spacing: 8) {
                    PageTitle(.onboardingInterestsTitle)
                    PageNote(.interestsNote)
                }
            }
        }
        .coversTopEdge(true)
        .onboardingPage { PrimaryButton(.onboardingContinue, action: onContinue).accessibilityIdentifier("continue") }
    }
}

/// Says why iOS is about to ask for a permission. Whoever says no can go on without it.
private struct AppsQuestion: View {
    let isAuthorized: Bool
    let onChoose: () -> Void
    let onDecline: () -> Void

    private var facts: [Fact] {
        var facts = [Fact(symbol: "lock", title: .onboardingCloseTitle, text: .onboardingCloseText)]
        if !isAuthorized {
            facts.append(Fact(symbol: "hand.raised", title: .onboardingPermissionTitle, text: .onboardingPermissionText))
        }
        return facts + [Fact(symbol: "eye.slash", title: .privacyAppsTitle, text: .setupPrivacy)]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                PageTitle(.onboardingAppsTitle)
                FactList(facts: facts)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
        }
        .coversTopEdge(true)
        .onboardingPage {
            PrimaryButton(.setupChooseApps, action: onChoose).accessibilityIdentifier("chooseApps")
            QuietButton(.onboardingNotNow, action: onDecline).accessibilityIdentifier("notNow")
        }
    }
}

/// In the page and not in the bar, where iOS would cut it off.
private struct PageTitle: View {
    let text: LocalizedStringResource

    init(_ text: LocalizedStringResource) { self.text = text }

    var body: some View {
        Text(text)
            .font(.title.bold())
            .foregroundStyle(Color.primary)
            .textCase(nil)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("onboardingTitle")
    }
}

private struct FactList: View {
    let facts: [Fact]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(facts) { FactRow(fact: $0).frame(maxWidth: .infinity, alignment: .leading) }
        }
    }
}

private extension View {
    /// The buttons stay in reach at the bottom, and whatever doesn't fit scrolls above them.
    func onboardingPage(@ViewBuilder buttons: () -> some View) -> some View {
        scrollBounceBehavior(.basedOnSize)
            .scrollIndicatorsFlash(onAppear: true)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 4, content: buttons)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                    // Text that scrolls by shouldn't show around the buttons.
                    .background(Color(.systemGroupedBackground))
            }
            .background(Color(.systemGroupedBackground))
            .navigationBarTitleDisplayMode(.inline)
    }
}

#if DEBUG
#Preview {
    OnboardingView(
        onboarding: DebugScene.makeOnboarding(isDone: false), blocking: DebugScene.firstStart.makeBlocking(),
        today: DebugScene.makeToday()) {}
}
#endif
