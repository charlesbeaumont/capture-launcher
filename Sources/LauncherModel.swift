import Foundation
import Observation

/// Stage machine driving the capture launcher. All transitions are synchronous
/// and in-memory; network and script work happens behind them via CaptureRouter.
@MainActor
@Observable
final class LauncherModel {
    enum Stage: Equatable {
        case compose      // typing the thought or pasting a URL
        case route        // destination picker below the dimmed text
    }

    private let store: DestinationStore
    private let router: CaptureRouter
    /// Hides the panel. The model decides when; the delegate does the hiding.
    private let onFinish: () -> Void

    private(set) var stage: Stage = .compose
    var composeText: String = ""
    var snippetKind: SnippetKind = .thought
    var query: String = "" {
        didSet {
            if query != oldValue {
                hint = nil
                refilter()
            }
        }
    }

    /// Multi-picked Second Brain destinations queued with Tab before pressing Enter.
    private(set) var selectedDestinations: [Destination] = []
    private(set) var selectionIndex = 0
    private(set) var ranked: [RankedDestination] = []
    private(set) var lastFilterMS: Double = 0
    private(set) var hint: String?

    init(
        store: DestinationStore,
        router: CaptureRouter,
        onFinish: @escaping () -> Void
    ) {
        self.store = store
        self.router = router
        self.onFinish = onFinish
    }

    // MARK: - Enabled provider state

    var secondBrainEnabled: Bool { ProviderID.secondBrain.isEnabled }
    var marginaliaEnabled: Bool { ProviderID.marginalia.isEnabled }
    var bearEnabled: Bool { ProviderID.bear.isEnabled }
    var hasEnabledDestinations: Bool { store.hasEnabledProvider }

    /// Pinned Inbox row when an Inbox-capable provider is enabled.
    var pinnedInbox: Destination? {
        if secondBrainEnabled {
            return Destination(provider: .secondBrain, ref: nil, title: "Inbox", kind: .inbox)
        }
        if bearEnabled {
            return Destination(provider: .bear, ref: nil, title: "Inbox", kind: .inbox)
        }
        return nil
    }

    // MARK: - Derived display state

    var containsURL: Bool {
        marginaliaEnabled && MarginaliaProvider.extractURLAndNote(from: composeText) != nil
    }

    var selectedIDs: Set<String> {
        Set(selectedDestinations.map(\.id))
    }

    var composePlaceholder: String {
        marginaliaEnabled ? "Capture a thought or URL…" : "Capture a thought…"
    }

    var queryPlaceholder: String {
        if !hasEnabledDestinations {
            return "no destinations enabled"
        }
        if !selectedDestinations.isEmpty {
            return "add label…"
        }
        if pinnedInbox != nil {
            return containsURL
                ? "route to…  enter → inbox  or pick Marginalia"
                : "route to…  enter → inbox"
        }
        return "route to…"
    }

    var hintText: String {
        if let hint { return hint }
        if !hasEnabledDestinations {
            return "open Settings (⌘,) from the menu bar to enable a destination · esc close"
        }
        if !selectedDestinations.isEmpty {
            return "↩ save (\(selectedDestinations.count)) · ⇥ toggle · ⌫ undo · ⌘T kind · esc back"
        }
        if secondBrainEnabled {
            return "↩ route · ⇥ multi-pick · ⌘T kind · esc back"
        }
        return "↩ route · esc back"
    }

    var routeHasRows: Bool { !ranked.isEmpty }

    // MARK: - Stage transitions & actions

    func cycleKind() {
        guard secondBrainEnabled else { return }
        snippetKind = snippetKind.next
    }

    func submitCompose() {
        let trimmed = composeText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            onFinish()
            return
        }
        query = ""
        hint = nil
        refilter()
        stage = .route
    }

    /// Tab in the route picker toggles the highlighted Second Brain entity into
    /// `selectedDestinations` so multiple people/projects/topics can be attached
    /// to one snippet.
    func toggleHighlightedSelection() {
        guard stage == .route, secondBrainEnabled, selectionIndex < ranked.count else { return }
        let dest = ranked[selectionIndex].destination

        guard dest.provider == .secondBrain, dest.kind != .inbox else {
            hint = "multi-pick is for Second Brain labels · ↩ to file to \(dest.title)"
            return
        }

        if let existingIdx = selectedDestinations.firstIndex(where: { $0.id == dest.id }) {
            selectedDestinations.remove(at: existingIdx)
        } else {
            selectedDestinations.append(dest)
        }
        hint = nil
        if !query.isEmpty {
            query = ""
        } else {
            refilter()
        }
    }

    /// Removes the last picked chip when Backspace is pressed on an empty query.
    func popLastSelection() -> Bool {
        guard stage == .route, query.isEmpty, !selectedDestinations.isEmpty else { return false }
        selectedDestinations.removeLast()
        hint = nil
        refilter()
        return true
    }

    func removeSelected(_ destination: Destination) {
        selectedDestinations.removeAll { $0.id == destination.id }
        hint = nil
        refilter()
    }

    func submitRoute() {
        let text = composeText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            onFinish()
            return
        }

        // Multi-pick active: file all selected Second Brain entities together.
        if !selectedDestinations.isEmpty {
            var targets = selectedDestinations
            let hasQuery = !query.trimmingCharacters(in: .whitespaces).isEmpty
            if hasQuery, selectionIndex < ranked.count {
                let candidate = ranked[selectionIndex].destination
                if candidate.provider == .secondBrain,
                   candidate.kind != .inbox,
                   !targets.contains(where: { $0.id == candidate.id }) {
                    targets.append(candidate)
                }
            }
            router.captureToSecondBrain(text: text, kind: snippetKind, destinations: targets)
            onFinish()
            return
        }

        // Single-destination (or Inbox) capture.
        guard selectionIndex < ranked.count else { return }
        let destination = ranked[selectionIndex].destination

        if destination.kind == .inbox {
            switch destination.provider {
            case .secondBrain:
                router.captureToSecondBrain(text: text, kind: snippetKind, destinations: [])
            case .bear:
                router.captureToBearInbox(text: text)
            default:
                break
            }
        } else if destination.provider == .secondBrain {
            router.captureToSecondBrain(text: text, kind: snippetKind, destinations: [destination])
        } else {
            router.file(text: text, to: destination)
        }
        onFinish()
    }

    func escape() {
        switch stage {
        case .route:
            stage = .compose
        case .compose:
            onFinish()
        }
    }

    func moveSelection(_ delta: Int) {
        guard !ranked.isEmpty else { return }
        selectionIndex = max(0, min(ranked.count - 1, selectionIndex + delta))
    }

    func refilter() {
        let start = CFAbsoluteTimeGetCurrent()
        // When multi-pick chips are active, filter strictly to Second Brain labels
        // and omit the pinned Inbox row so Enter cleanly saves the selected set.
        let candidates: [IndexedDestination]
        let pinned: Destination?
        if selectedDestinations.isEmpty {
            candidates = store.indexed
            pinned = pinnedInbox
        } else {
            candidates = store.indexed.filter { $0.destination.provider == .secondBrain }
            pinned = nil
        }

        ranked = DestinationRanker.rank(
            indexed: candidates,
            query: query,
            usageIndex: store.usageIndex,
            pinned: pinned,
            preferWiki: selectedDestinations.isEmpty && containsURL
        )
        lastFilterMS = (CFAbsoluteTimeGetCurrent() - start) * 1000
        selectionIndex = 0
    }
}
