import Foundation

/// Captures shared URLs into isolated Marginalia wikis.
///
/// Discovery reads `<marginaliaPath>/config/wikis.yaml` directly (zero I/O
/// latency on the typing path). Filing hands the URL + optional note off to
/// `scripts/capture_url.py`, which owns local Readability extraction, raw
/// bookmark deduplication, graph ingestion, linting, and QMD refresh.
struct MarginaliaProvider: DestinationProvider {
    nonisolated static let repoPathKey = "marginaliaPath"
    nonisolated static let autoIngestKey = "marginaliaAutoIngest"
    nonisolated static let defaultRepoPath = "~/Workspace/marginalia"

    var id: ProviderID { .marginalia }

    enum Failure: LocalizedError {
        case missingConfig(String)
        case missingURL
        case missingScript(String)
        case scriptFailed(Int32, String)

        var errorDescription: String? {
            switch self {
            case .missingConfig(let path): "Marginalia config not found at \(path)"
            case .missingURL: "No http(s) URL found to capture into Marginalia"
            case .missingScript(let path): "Marginalia capture script not found at \(path)"
            case .scriptFailed(let code, let detail): "Marginalia capture failed (exit \(code)): \(detail)"
            }
        }
    }

    struct WikiConfig: Equatable, Sendable {
        let slug: String
        let title: String
    }

    nonisolated static var repoPath: String {
        let stored = UserDefaults.standard.string(forKey: repoPathKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let raw = stored.isEmpty ? defaultRepoPath : stored
        return (raw as NSString).expandingTildeInPath
    }

    nonisolated static var autoIngest: Bool {
        if let stored = UserDefaults.standard.object(forKey: autoIngestKey) as? Bool {
            return stored
        }
        return true
    }

    func listDestinations() async throws -> [Destination] {
        let configPath = (Self.repoPath as NSString).appendingPathComponent("config/wikis.yaml")
        guard FileManager.default.fileExists(atPath: configPath) else {
            throw Failure.missingConfig(configPath)
        }
        let content = try String(contentsOfFile: configPath, encoding: .utf8)
        let wikis = Self.parseWikisYAML(content)
        return wikis.map { wiki in
            Destination(
                provider: .marginalia,
                ref: wiki.slug,
                title: wiki.title,
                kind: .wiki,
                lastModified: nil
            )
        }
    }

    func file(text: String, datetime: String, to destination: Destination, requestID: UUID) async throws {
        guard let slug = destination.ref, !slug.isEmpty else {
            throw Failure.missingConfig("missing wiki slug for \(destination.title)")
        }
        guard let parsed = Self.extractURLAndNote(from: text) else {
            throw Failure.missingURL
        }
        let scriptPath = (Self.repoPath as NSString).appendingPathComponent("scripts/capture_url.py")
        guard FileManager.default.fileExists(atPath: scriptPath) else {
            throw Failure.missingScript(scriptPath)
        }

        var args = [scriptPath, parsed.url, "--wiki", slug, "--json"]
        if !parsed.note.isEmpty {
            args.append(contentsOf: ["--note", parsed.note])
        }
        if !Self.autoIngest {
            args.append("--no-ingest")
        }

        try await Self.runPython(args: args, workingDirectory: Self.repoPath)
    }

    // MARK: - Pure parsing helpers (testable)

    /// Minimal parser for `config/wikis.yaml` matching Marginalia's `common.py`.
    nonisolated static func parseWikisYAML(_ yaml: String) -> [WikiConfig] {
        var results: [WikiConfig] = []
        var inWikisSection = false
        var currentSlug: String?
        var currentTitle: String?

        func flush() {
            guard let slug = currentSlug else { return }
            let title = (currentTitle?.isEmpty == false) ? currentTitle! : slug.capitalized
            results.append(WikiConfig(slug: slug, title: title))
            currentSlug = nil
            currentTitle = nil
        }

        for rawLine in yaml.split(separator: "\n", omittingEmptySubsequences: false) {
            let withoutComment = rawLine.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).first ?? ""
            let line = String(withoutComment)
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }

            let indent = line.prefix(while: { $0 == " " }).count
            if indent == 0 && trimmed.hasSuffix(":") {
                flush()
                inWikisSection = (trimmed == "wikis:")
                continue
            }
            guard inWikisSection else { continue }

            if indent == 2 && trimmed.hasSuffix(":") {
                flush()
                currentSlug = String(trimmed.dropLast()).trimmingCharacters(in: .whitespaces)
            } else if indent == 4, currentSlug != nil, trimmed.hasPrefix("title:") {
                let rawValue = trimmed.dropFirst("title:".count)
                    .trimmingCharacters(in: .whitespaces)
                    .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
                currentTitle = rawValue
            }
        }
        flush()
        return results
    }

    /// Finds the first http(s) URL in `text` and returns `(url, remainingNote)`.
    nonisolated static func extractURLAndNote(from text: String) -> (url: String, note: String)? {
        let pattern = #"https?://[^\s<>"]+"#
        guard let range = text.range(of: pattern, options: .regularExpression) else {
            return nil
        }
        var url = String(text[range])
        while let last = url.last, ".,;:!?)]}".contains(last) {
            // Keep balanced closing parens in Wikipedia-style URLs
            if last == ")" && url.filter({ $0 == "(" }).count >= url.filter({ $0 == ")" }).count {
                break
            }
            url.removeLast()
        }
        guard URL(string: url)?.host != nil else { return nil }

        let before = text[..<range.lowerBound]
        let after = text[range.upperBound...]
        let remainder = (String(before) + " " + String(after))
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: " -–—:"))
        return (url, remainder)
    }

    // MARK: - Async Process runner

    nonisolated private static func runPython(args: [String], workingDirectory: String) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
                process.arguments = args
                process.currentDirectoryURL = URL(fileURLWithPath: workingDirectory)

                var env = ProcessInfo.processInfo.environment
                let home = FileManager.default.homeDirectoryForCurrentUser.path
                let extra = [
                    "\(home)/.local/bin",
                    "\(home)/.local/share/mise/shims",
                    "/opt/homebrew/bin",
                    "/usr/local/bin",
                ]
                let currentPath = env["PATH"] ?? "/usr/bin:/bin"
                env["PATH"] = (extra + [currentPath]).joined(separator: ":")
                process.environment = env

                let stdoutPipe = Pipe()
                let stderrPipe = Pipe()
                process.standardOutput = stdoutPipe
                process.standardError = stderrPipe

                do {
                    try process.run()
                } catch {
                    continuation.resume(throwing: error)
                    return
                }

                // Read pipes before waitUntilExit to avoid pipe buffer deadlocks.
                let stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()

                if process.terminationStatus == 0 {
                    continuation.resume()
                } else {
                    let errText = (String(data: stderrData, encoding: .utf8) ?? "")
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    let outText = (String(data: stdoutData, encoding: .utf8) ?? "")
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    let detail = errText.isEmpty ? outText : errText
                    let summary = detail
                        .split(separator: "\n")
                        .map { $0.trimmingCharacters(in: .whitespaces) }
                        .last(where: { !$0.isEmpty }) ?? detail
                    continuation.resume(throwing: Failure.scriptFailed(process.terminationStatus, String(summary.suffix(300))))
                }
            }
        }
    }
}
