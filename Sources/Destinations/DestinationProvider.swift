import Foundation

/// A system Capture can file into. Every provider's destinations merge into
/// one picker list; the provider owns how a capture is written.
enum ProviderID: String, Codable, Sendable, CaseIterable {
    case secondBrain, marginalia, fifteenFive, bear

    var displayName: String {
        switch self {
        case .secondBrain: "Second Brain"
        case .marginalia: "Marginalia"
        case .fifteenFive: "15Five"
        case .bear: "Bear"
        }
    }

    var enabledKey: String { "destination.\(rawValue).enabled" }

    /// Honors explicit user toggle in Settings. On a fresh install, Second Brain
    /// starts on, Marginalia starts on only if its local config exists, and
    /// 15Five / Bear start off until enabled and configured in Settings.
    nonisolated var isEnabled: Bool {
        if let stored = UserDefaults.standard.object(forKey: enabledKey) as? Bool {
            return stored
        }
        switch self {
        case .secondBrain:
            return true
        case .marginalia:
            let cfg = (MarginaliaProvider.repoPath as NSString).appendingPathComponent("config/wikis.yaml")
            return FileManager.default.fileExists(atPath: cfg)
        case .fifteenFive, .bear:
            return false
        }
    }

    nonisolated func setEnabled(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: enabledKey)
    }
}

protocol DestinationProvider: Sendable {
    var id: ProviderID { get }
    func listDestinations() async throws -> [Destination]
    /// Writes `text` verbatim. `datetime` is the capture's own timestamp
    /// (`yyyy-MM-dd HH:mm`); `requestID` lets a retried write land once.
    func file(text: String, datetime: String, to destination: Destination, requestID: UUID) async throws
}
