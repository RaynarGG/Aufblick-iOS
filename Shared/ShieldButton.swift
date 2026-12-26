/// What the main button on the shield can do on this version of iOS.
nonisolated enum ShieldButton {
    /// Since iOS 26.5 a shield can open the app it belongs to. Before that, its button starts a session.
    static var opensAufblick: Bool {
        if #available(iOS 26.5, *) { true } else { false }
    }
}
