import Foundation

enum APIError: LocalizedError {
    case network
    case timedOut
    case badResponse
    case tooLarge
    case server(String)

    var errorDescription: String? {
        switch self {
        case .network: return "You seem to be offline. Check your connection and try again. Your recording is saved."
        case .timedOut: return "That took too long. Try again; long lectures can take a few minutes."
        case .badResponse: return "The notes came back in a shape we couldn't read. Please try again."
        case .tooLarge: return "That file is too large to send. Try a smaller PDF, or paste the text."
        case .server(let message): return message
        }
    }
}

struct AskAnswer: Decodable {
    let answer: String
    let inMaterial: Bool
}

/// Talks to the small server that holds the Claude API key.
final class APIClient {
    static let shared = APIClient()

    private struct PackBody: Encodable {
        let kind: String
        let text: String
        let pdf: String?
        let title: String
        let level: String
    }

    private struct AskBody: Encodable {
        struct Turn: Encodable {
            let role: String
            let text: String
        }

        let title: String
        let material: String
        let question: String
        let history: [Turn]
    }

    private struct ErrorBody: Decodable {
        let error: String
    }

    var isDemoMode: Bool { AppConfig.apiBaseURL.isEmpty }

    func makePack(source: PackSource, text: String, pdf: Data?, title: String,
                  level: StudyLevel, userID: String) async throws -> PackPayload {
        if isDemoMode {
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            return DemoContent.pack(for: source, title: title, text: text)
        }
        let body = PackBody(kind: source.serverKind, text: text, pdf: pdf?.base64EncodedString(),
                            title: title, level: level.rawValue)
        // Two Claude calls run side by side on the server; a long lecture can take a few minutes.
        return try await post("api/pack", body: body, userID: userID, timeout: 310)
    }

    func ask(pack: SavedPack, question: String, userID: String) async throws -> AskAnswer {
        if isDemoMode {
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            return DemoContent.answer(to: question, in: pack)
        }
        let history = pack.conversation.suffix(8).map {
            AskBody.Turn(role: $0.fromStudent ? "student" : "backrow", text: $0.text)
        }
        let body = AskBody(title: pack.title, material: pack.askMaterial, question: question, history: Array(history))
        return try await post("api/ask", body: body, userID: userID, timeout: 70)
    }

    private func post<Body: Encodable, Response: Decodable>(_ path: String, body: Body, userID: String,
                                                           timeout: TimeInterval) async throws -> Response {
        guard let base = URL(string: AppConfig.apiBaseURL) else {
            throw APIError.server("The server address in AppConfig.apiBaseURL isn't a valid URL.")
        }
        var request = URLRequest(url: base.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(userID, forHTTPHeaderField: "X-App-User-Id")
        if !AppConfig.appKey.isEmpty {
            request.setValue(AppConfig.appKey, forHTTPHeaderField: "X-App-Key")
        }
        request.httpBody = try JSONEncoder().encode(body)

        let result: (Data, URLResponse)
        do {
            result = try await URLSession.shared.data(for: request)
        } catch let error as URLError where error.code == .timedOut {
            throw APIError.timedOut
        } catch {
            throw APIError.network
        }
        let data = result.0
        guard let http = result.1 as? HTTPURLResponse else { throw APIError.badResponse }

        guard http.statusCode == 200 else {
            let message = (try? JSONDecoder().decode(ErrorBody.self, from: data))?.error
            switch http.statusCode {
            case 413: throw APIError.tooLarge
            default: throw APIError.server(message ?? "Something went wrong (error \(http.statusCode)). Please try again.")
            }
        }
        do {
            return try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw APIError.badResponse
        }
    }
}
