import Foundation

/// Second Brain snippet kind. Defaults to `thought`; `thread` flags a quiet
/// radar item (`●`), `decision` marks a decision (`◆`).
enum SnippetKind: String, Codable, Sendable, CaseIterable {
    case thought, thread, decision

    var next: SnippetKind {
        switch self {
        case .thought: .thread
        case .thread: .decision
        case .decision: .thought
        }
    }

    var badgeLabel: String? {
        switch self {
        case .thought: nil
        case .thread: "● thread"
        case .decision: "◆ decision"
        }
    }
}

/// One routable target in the picker. `ref` is the provider's own id for it
/// (e.g. `person:1` / `project:9` for Second Brain, wiki slug for Marginalia,
/// user id for 15Five, note id for Bear). The Inbox is synthetic and files
/// unassigned into Second Brain.
struct Destination: Codable, Identifiable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable {
        case inbox, project, personal, person, topic, wiki, list, agenda, oneOnOne

        var label: String {
            switch self {
            case .oneOnOne: "15Five"
            case .wiki: "marginalia"
            default: rawValue
            }
        }
    }

    let provider: ProviderID
    /// nil only for the synthetic Inbox row.
    let ref: String?
    let title: String
    let kind: Kind
    var lastModified: Date?

    /// Provider-qualified, so the same person across providers never collides.
    var id: String { ref.map { "\(provider.rawValue):\($0)" } ?? "inbox" }

    static let inbox = Destination(provider: .secondBrain, ref: nil, title: "Inbox", kind: .inbox)
}

/// Precomputed normalization so per-keystroke ranking allocates nothing.
struct IndexedDestination: Sendable {
    let destination: Destination
    let normalizedTitle: String
    let words: [String]
    /// The type label, so typing `project`, `personal`, `topic`, `person`, or
    /// `marginalia` lists every destination of that kind.
    let normalizedKind: String

    init(_ destination: Destination) {
        self.destination = destination
        normalizedTitle = destination.title
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        words = normalizedTitle
            .split(whereSeparator: { " -/&,".contains($0) })
            .map(String.init)
        normalizedKind = destination.kind.label
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}
