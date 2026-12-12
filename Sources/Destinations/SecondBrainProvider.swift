import Foundation

/// Talks to the warm local Second Brain Based sidecar over HTTP
/// (`GET /destinations`, `POST /capture-snippet`, see ADR-0006).
struct SecondBrainProvider: DestinationProvider {
    nonisolated static let baseURLKey = "secondBrainURL"
    nonisolated static let defaultBaseURL = "http://127.0.0.1:1234"

    var id: ProviderID { .secondBrain }

    enum Failure: LocalizedError {
        case invalidBaseURL(String)
        case invalidDestinationRef(String)
        case httpError(Int, String)
        case badResponse(String)

        var errorDescription: String? {
            switch self {
            case .invalidBaseURL(let url): "Invalid Second Brain URL: \(url)"
            case .invalidDestinationRef(let ref): "Invalid Second Brain destination ref: \(ref)"
            case .httpError(let code, let body): "Second Brain HTTP \(code): \(body)"
            case .badResponse(let msg): "Second Brain response error: \(msg)"
            }
        }
    }

    struct EntityRef: Codable, Hashable, Sendable {
        let type: String
        let id: Int
    }

    struct DestinationsResponse: Decodable {
        struct Row: Decodable {
            let id: Int
            let type: String
            let scope: String?
            let slug: String
            let name: String
            let updatedAt: Double?
        }
        let destinations: [Row]
    }

    struct CapturePayload: Encodable {
        let body: String
        let kind: String
        let destinations: [EntityRef]
        let requestId: String
        let capturedAt: Int64
    }

    struct CaptureResponse: Decodable {
        let id: Int
        let duplicate: Bool
        let unassigned: Bool?
    }

    nonisolated static var baseURLString: String {
        let stored = UserDefaults.standard.string(forKey: baseURLKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return stored.isEmpty ? defaultBaseURL : stored
    }

    private func endpoint(_ path: String) throws -> URL {
        let raw = Self.baseURLString.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(raw)/\(path)") else {
            throw Failure.invalidBaseURL(raw)
        }
        return url
    }

    func listDestinations() async throws -> [Destination] {
        var req = URLRequest(url: try endpoint("destinations"))
        req.timeoutInterval = 5
        let (data, response) = try await URLSession.shared.data(for: req)
        try Self.validateHTTP(response, data: data)
        let decoded = try JSONDecoder().decode(DestinationsResponse.self, from: data)
        return Self.destinations(from: decoded.destinations)
    }

    func file(text: String, datetime: String, to destination: Destination, requestID: UUID) async throws {
        let refs = try [Self.parseRef(destination)]
        _ = try await capture(
            text: text,
            kind: .thought,
            entityRefs: refs,
            capturedAtMs: Int64(Date().timeIntervalSince1970 * 1000),
            requestID: requestID
        )
    }

    @discardableResult
    func capture(
        text: String,
        kind: SnippetKind,
        destinations: [Destination],
        timestamp: Date,
        requestID: UUID
    ) async throws -> CaptureResponse {
        let refs = try destinations.map(Self.parseRef)
        return try await capture(
            text: text,
            kind: kind,
            entityRefs: refs,
            capturedAtMs: Int64(timestamp.timeIntervalSince1970 * 1000),
            requestID: requestID
        )
    }

    @discardableResult
    func capture(
        text: String,
        kind: SnippetKind,
        entityRefs: [EntityRef],
        capturedAtMs: Int64,
        requestID: UUID
    ) async throws -> CaptureResponse {
        var req = URLRequest(url: try endpoint("capture-snippet"))
        req.httpMethod = "POST"
        req.timeoutInterval = 10
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload = CapturePayload(
            body: text,
            kind: kind.rawValue,
            destinations: entityRefs,
            requestId: requestID.uuidString,
            capturedAt: capturedAtMs
        )
        req.httpBody = try JSONEncoder().encode(payload)

        let (data, response) = try await URLSession.shared.data(for: req)
        try Self.validateHTTP(response, data: data)
        do {
            return try JSONDecoder().decode(CaptureResponse.self, from: data)
        } catch {
            let preview = String(data: data.prefix(200), encoding: .utf8) ?? ""
            throw Failure.badResponse("\(error.localizedDescription) (\(preview))")
        }
    }

    // MARK: - Pure mapping helpers (testable)

    nonisolated static func destinations(from rows: [DestinationsResponse.Row]) -> [Destination] {
        rows.compactMap { row -> Destination? in
            guard !row.name.isEmpty, let kind = destinationKind(type: row.type, scope: row.scope) else {
                return nil
            }
            let modified = row.updatedAt.map { Date(timeIntervalSince1970: $0 / 1000.0) }
            return Destination(
                provider: .secondBrain,
                ref: "\(row.type):\(row.id)",
                title: row.name,
                kind: kind,
                lastModified: modified
            )
        }
        .sorted { ($0.lastModified ?? .distantPast) > ($1.lastModified ?? .distantPast) }
    }

    nonisolated static func destinationKind(type: String, scope: String?) -> Destination.Kind? {
        switch type {
        case "person": return .person
        case "project": return scope == "personal" ? .personal : .project
        case "topic": return .topic
        default: return nil
        }
    }

    nonisolated static func parseRef(_ destination: Destination) throws -> EntityRef {
        guard let ref = destination.ref else {
            throw Failure.invalidDestinationRef(destination.title)
        }
        let parts = ref.split(separator: ":", maxSplits: 1)
        guard parts.count == 2, let entityId = Int(parts[1]), entityId > 0 else {
            throw Failure.invalidDestinationRef(ref)
        }
        return EntityRef(type: String(parts[0]), id: entityId)
    }

    nonisolated private static func validateHTTP(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else {
            throw Failure.badResponse("non-HTTP response")
        }
        guard (200...299).contains(http.statusCode) else {
            let body = String(data: data.prefix(300), encoding: .utf8) ?? ""
            throw Failure.httpError(http.statusCode, body)
        }
    }
}
