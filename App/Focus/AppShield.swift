import Foundation

/// Opens and closes the protected apps. The rules live in AufblickCore; this only carries them out.
protocol AppShield {
    func openApps(from start: Date, until end: Date) throws
    func closeApps()
}

/// Does nothing. For the simulator and UI tests, where Screen Time isn't available.
struct InactiveShield: AppShield {
    func openApps(from start: Date, until end: Date) {}
    func closeApps() {}
}
