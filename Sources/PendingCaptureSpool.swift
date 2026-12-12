import Foundation

/// Never-lose local spool for Second Brain captures when the local Based
/// sidecar is temporarily unreachable or restarting. Every item keeps its
/// original `requestID`, so automatic replay on reconnect is strictly idempotent.
actor PendingCaptureSpool {
    struct Entry: Codable, Sendable {
        let requestID: UUID
        let text: String
        let kind: SnippetKind
        let entityRefs: [SecondBrainProvider.EntityRef]
        let capturedAtMs: Int64
        let targetDescription: String
    }

    private let fileURL: URL

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Capture", isDirectory: true)
            self.fileURL = support.appendingPathComponent("pending-captures.jsonl")
        }
    }

    func count() -> Int {
        loadEntries().count
    }

    func enqueue(_ entry: Entry) {
        var entries = loadEntries()
        if entries.contains(where: { $0.requestID == entry.requestID }) { return }
        entries.append(entry)
        saveEntries(entries)
    }

    /// Replays all queued captures in FIFO order. Returns how many succeeded.
    @discardableResult
    func drain(using provider: SecondBrainProvider) async -> Int {
        let entries = loadEntries()
        guard !entries.isEmpty else { return 0 }

        var remaining: [Entry] = []
        var sent = 0
        for (index, entry) in entries.enumerated() {
            do {
                _ = try await provider.capture(
                    text: entry.text,
                    kind: entry.kind,
                    entityRefs: entry.entityRefs,
                    capturedAtMs: entry.capturedAtMs,
                    requestID: entry.requestID
                )
                sent += 1
            } catch {
                // Stop draining on first transport failure; keep this and subsequent items.
                remaining.append(contentsOf: entries[index...])
                break
            }
        }

        if remaining.count != entries.count {
            saveEntries(remaining)
        }
        return sent
    }

    private func loadEntries() -> [Entry] {
        guard let data = try? Data(contentsOf: fileURL),
              let content = String(data: data, encoding: .utf8) else {
            return []
        }
        let decoder = JSONDecoder()
        return content
            .split(separator: "\n", omittingEmptySubsequences: true)
            .compactMap { line in
                try? decoder.decode(Entry.self, from: Data(line.utf8))
            }
    }

    private func saveEntries(_ entries: [Entry]) {
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        if entries.isEmpty {
            try? FileManager.default.removeItem(at: fileURL)
            return
        }
        let encoder = JSONEncoder()
        let lines = entries.compactMap { entry -> String? in
            guard let data = try? encoder.encode(entry) else { return nil }
            return String(data: data, encoding: .utf8)
        }
        let payload = lines.joined(separator: "\n") + "\n"
        try? Data(payload.utf8).write(to: fileURL, options: .atomic)
    }
}
