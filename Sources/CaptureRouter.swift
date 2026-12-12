import Foundation
import Observation

/// Orchestrates all capture writes. Callers are synchronous and optimistic —
/// the panel hides immediately; every method runs its work in a background Task.
///
/// Invariant: a capture is NEVER lost.
/// - Second Brain writes spool to `PendingCaptureSpool` on error and replay
///   automatically on reconnect (idempotent via `requestID`).
/// - 15Five failures park into Second Brain Inbox (if enabled), Bear Inbox
///   (if enabled), or `failed-captures.jsonl`.
/// - Marginalia failures log the URL to `failed-wiki-urls.jsonl` + notify.
@MainActor
@Observable
final class CaptureRouter {
    private let secondBrain: SecondBrainProvider
    private let bear: BearCLI
    private let store: DestinationStore
    let spool: PendingCaptureSpool

    private(set) var pendingCount: Int = 0

    init(
        secondBrain: SecondBrainProvider,
        bear: BearCLI,
        store: DestinationStore,
        spool: PendingCaptureSpool = PendingCaptureSpool()
    ) {
        self.secondBrain = secondBrain
        self.bear = bear
        self.store = store
        self.spool = spool
    }

    private static let datetimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()

    // MARK: - Public entry points (all optimistic)

    /// Capture to Second Brain: empty `destinations` lands in Inbox
    /// (`unassigned: true`); one or more destinations attach all labels in one
    /// atomic snippet write.
    func captureToSecondBrain(
        text: String,
        kind: SnippetKind = .thought,
        destinations: [Destination] = [],
        timestamp: Date = Date()
    ) {
        for dest in destinations where dest.kind != .inbox {
            store.recordUsage(dest)
        }
        let requestID = UUID()
        let capturedAtMs = Int64(timestamp.timeIntervalSince1970 * 1000)
        let label = destinations.isEmpty
            ? "Inbox"
            : destinations.map(\.title).joined(separator: ", ")
        let refs = destinations.compactMap { try? SecondBrainProvider.parseRef($0) }

        Task {
            do {
                let res = try await secondBrain.capture(
                    text: text,
                    kind: kind,
                    entityRefs: refs,
                    capturedAtMs: capturedAtMs,
                    requestID: requestID
                )
                Self.logRouting(
                    source: "capture",
                    text: text,
                    destination: label,
                    noteId: "secondBrain:snippet:\(res.id)"
                )
            } catch {
                await spool.enqueue(PendingCaptureSpool.Entry(
                    requestID: requestID,
                    text: text,
                    kind: kind,
                    entityRefs: refs,
                    capturedAtMs: capturedAtMs,
                    targetDescription: label
                ))
                self.pendingCount = await spool.count()
                Self.logRouting(source: "spooled", text: text, destination: label, noteId: nil)
                Notify.failure("Second Brain unavailable — queued for automatic retry (\(label)). \(error.localizedDescription)")
            }
        }
    }

    /// Plain capture to Bear's Inbox note (used when Second Brain is disabled
    /// and Bear is enabled with an Inbox note id).
    func captureToBearInbox(text: String, timestamp: Date = Date()) {
        let block = "**\(Self.datetimeFormatter.string(from: timestamp))**\n\(text)"
        let inboxId = DestinationStore.inboxNoteId
        guard !inboxId.isEmpty else {
            DailyCapture.send(text)
            Self.logRouting(source: "capture", text: text, destination: "Inbox (Bear)", noteId: nil)
            return
        }
        Task {
            do {
                try await bear.casEdit(noteId: inboxId) { content in
                    Self.prepending(block: block, to: content)
                }
                Self.logRouting(source: "capture", text: text, destination: "Inbox (Bear)", noteId: inboxId)
            } catch {
                DailyCapture.send(text)
                Notify.failure("Bear Inbox write via bearcli failed — sent via Bear URL instead. \(error.localizedDescription)")
            }
        }
    }

    /// Routed capture to a non-Second-Brain provider (Marginalia, 15Five, Bear).
    func file(text: String, to destination: Destination, timestamp: Date = Date()) {
        store.recordUsage(destination)
        let datetime = Self.datetimeFormatter.string(from: timestamp)
        let requestID = UUID()
        let label = Self.markerLabel(destination)

        Task {
            guard let provider = store.provider(destination.provider), destination.provider.isEnabled else {
                handleProviderFailure(
                    text: text,
                    destination: destination,
                    label: label,
                    reason: "\(destination.provider.displayName) is switched off"
                )
                return
            }
            do {
                try await provider.file(text: text, datetime: datetime, to: destination, requestID: requestID)
                Self.logRouting(source: "capture", text: text, destination: label, noteId: destination.id)
            } catch {
                handleProviderFailure(
                    text: text,
                    destination: destination,
                    label: label,
                    reason: error.localizedDescription
                )
            }
        }
    }

    /// Replays any locally spooled Second Brain captures when the sidecar is up.
    func drainPendingCaptures() {
        Task {
            _ = await spool.drain(using: secondBrain)
            self.pendingCount = await spool.count()
        }
    }

    // MARK: - Failure handling

    private func handleProviderFailure(
        text: String,
        destination: Destination,
        label: String,
        reason: String
    ) {
        switch destination.provider {
        case .marginalia:
            Self.logFailedWikiCapture(text: text, wiki: destination.ref ?? destination.title, reason: reason)
            Self.logRouting(source: "failed", text: text, destination: label, noteId: destination.id)
            Notify.failure("Marginalia capture to \(destination.title) failed: \(reason)")
        case .fifteenFive:
            if ProviderID.secondBrain.isEnabled {
                captureToSecondBrain(text: "\(text)\n\n→ \(label)", kind: .thought, destinations: [])
                Notify.failure("Filing to \(label) failed — parked in Second Brain Inbox. \(reason)")
            } else if ProviderID.bear.isEnabled {
                DailyCapture.send(text, marker: label)
                Self.logRouting(source: "fallback", text: text, destination: label, noteId: nil)
                Notify.failure("Filing to \(label) failed — parked in Bear Inbox. \(reason)")
            } else {
                Self.logFailedCapture(text: text, destination: label, reason: reason)
                Self.logRouting(source: "failed", text: text, destination: label, noteId: destination.id)
                Notify.failure("Filing to \(label) failed (saved locally to failed-captures.jsonl). \(reason)")
            }
        case .bear:
            DailyCapture.send(text, marker: destination.title)
            Self.logRouting(source: "fallback", text: text, destination: label, noteId: nil)
            Notify.failure("Filing to \(label) failed — parked via Bear URL. \(reason)")
        case .secondBrain:
            captureToSecondBrain(text: text, kind: .thought, destinations: [destination])
        }
    }

    nonisolated static func markerLabel(_ destination: Destination) -> String {
        destination.provider == .secondBrain
            ? destination.title
            : "\(destination.title) (\(destination.provider.displayName))"
    }

    nonisolated private static func prepending(block: String, to content: String) -> String {
        if content.hasPrefix("# "), let firstBreak = content.firstIndex(of: "\n") {
            let head = content[..<firstBreak]
            let rest = content[content.index(after: firstBreak)...]
            return "\(head)\n\(block)\n\n\(rest)"
        }
        return "\(block)\n\n\(content)"
    }

    // MARK: - Logs

    nonisolated private static var supportDir: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Capture", isDirectory: true)
    }

    nonisolated private static var logDir: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/Capture", isDirectory: true)
    }

    nonisolated private static var routingLogURL: URL {
        logDir.appendingPathComponent("routings.jsonl")
    }

    nonisolated private static var failedWikiURL: URL {
        supportDir.appendingPathComponent("failed-wiki-urls.jsonl")
    }

    nonisolated private static var failedCaptureURL: URL {
        supportDir.appendingPathComponent("failed-captures.jsonl")
    }

    nonisolated static func logRouting(source: String, text: String, destination: String, noteId: String?) {
        struct Record: Codable {
            let ts: String
            let source: String
            let text: String
            let destination: String
            let noteId: String?
        }
        let record = Record(
            ts: ISO8601DateFormatter().string(from: Date()),
            source: source, text: text, destination: destination, noteId: noteId
        )
        appendJSONLine(record, to: routingLogURL)
    }

    nonisolated private static func logFailedWikiCapture(text: String, wiki: String, reason: String) {
        struct Record: Codable {
            let ts: String
            let wiki: String
            let text: String
            let reason: String
        }
        let record = Record(
            ts: ISO8601DateFormatter().string(from: Date()),
            wiki: wiki, text: text, reason: reason
        )
        appendJSONLine(record, to: failedWikiURL)
    }

    nonisolated private static func logFailedCapture(text: String, destination: String, reason: String) {
        struct Record: Codable {
            let ts: String
            let destination: String
            let text: String
            let reason: String
        }
        let record = Record(
            ts: ISO8601DateFormatter().string(from: Date()),
            destination: destination, text: text, reason: reason
        )
        appendJSONLine(record, to: failedCaptureURL)
    }

    nonisolated private static func appendJSONLine<T: Encodable>(_ record: T, to url: URL) {
        guard var data = try? JSONEncoder().encode(record) else { return }
        data.append(Data("\n".utf8))
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? data.write(to: url)
        }
    }
}
