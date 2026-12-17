import Foundation

public struct HttpCallResult: Sendable, Equatable {
    public let code: Int
    public let body: String
    public let isSuccessful: Bool

    public init(code: Int, body: String, isSuccessful: Bool) {
        self.code = code
        self.body = body
        self.isSuccessful = isSuccessful
    }
}

public struct ApiError: LocalizedError, Sendable, Equatable {
    public let statusCode: Int
    public let message: String

    public init(statusCode: Int, message: String) {
        self.statusCode = statusCode
        self.message = message
    }

    public var errorDescription: String? { message }
}

public protocol HTTPTransport: Sendable {
    func send(
        method: String,
        url: URL,
        body: Data?,
        headers: [String: String]
    ) async throws -> HttpCallResult
}

public final class URLSessionHTTPTransport: HTTPTransport, @unchecked Sendable {
    private let session: URLSession

    public init(configuration: URLSessionConfiguration = .default) {
        let config = configuration
        config.timeoutIntervalForRequest = 35
        config.timeoutIntervalForResource = 60
        self.session = URLSession(configuration: config)
    }

    public init(session: URLSession) {
        self.session = session
    }

    public func send(
        method: String,
        url: URL,
        body: Data?,
        headers: [String: String]
    ) async throws -> HttpCallResult {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("boostupgh-ios", forHTTPHeaderField: "X-Client-Platform")

        for (key, value) in headers where !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            request.setValue(value, forHTTPHeaderField: key)
        }

        if let body {
            request.httpBody = body
            request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        }

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw ApiError(statusCode: 0, message: "Invalid HTTP response from server.")
        }
        let responseBody = String(data: data, encoding: .utf8) ?? ""
        return HttpCallResult(
            code: httpResponse.statusCode,
            body: responseBody,
            isSuccessful: (200..<300).contains(httpResponse.statusCode)
        )
    }
}

public final class BoostUpNetworkClient: Sendable {
    private let transport: HTTPTransport
    private let decoder: JSONDecoder

    public init(transport: HTTPTransport = URLSessionHTTPTransport()) {
        self.transport = transport
        self.decoder = JSONDecoder()
    }

    public func get(
        url: String,
        headers: [String: String] = [:]
    ) async throws -> HttpCallResult {
        guard let parsed = URL(string: url) else {
            throw ApiError(statusCode: 0, message: "Invalid URL: \(url)")
        }
        return try await transport.send(method: "GET", url: parsed, body: nil, headers: headers)
    }

    public func postJson(
        url: String,
        jsonBody: [String: Any],
        headers: [String: String] = [:]
    ) async throws -> HttpCallResult {
        guard let parsed = URL(string: url) else {
            throw ApiError(statusCode: 0, message: "Invalid URL: \(url)")
        }
        let data = try JSONSerialization.data(withJSONObject: jsonBody, options: [])
        return try await transport.send(method: "POST", url: parsed, body: data, headers: headers)
    }

    public func patchJson(
        url: String,
        jsonBody: [String: Any],
        headers: [String: String] = [:]
    ) async throws -> HttpCallResult {
        guard let parsed = URL(string: url) else {
            throw ApiError(statusCode: 0, message: "Invalid URL: \(url)")
        }
        let data = try JSONSerialization.data(withJSONObject: jsonBody, options: [])
        return try await transport.send(method: "PATCH", url: parsed, body: data, headers: headers)
    }

    public func parseObject<T: Decodable>(_ type: T.Type, from json: String) -> T? {
        guard !json.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let data = json.data(using: .utf8) else {
            return nil
        }
        return try? decoder.decode(T.self, from: data)
    }

    public func parseList<T: Decodable>(_ type: T.Type, from json: String) -> [T] {
        guard !json.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let data = json.data(using: .utf8),
              let decoded = try? decoder.decode([T].self, from: data) else {
            return []
        }
        return decoded
    }

    public func extractErrorMessage(_ result: HttpCallResult, fallback: String) -> String {
        let trimmed = result.body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let data = trimmed.data(using: .utf8) else {
            return "\(fallback) (HTTP \(result.code))"
        }

        if let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            let keys = ["error_description", "message", "error", "msg", "details"]
            for key in keys {
                if let val = dict[key] as? String,
                   !val.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                   val != "null" {
                    return val
                }
            }
        } else if let arr = try? JSONSerialization.jsonObject(with: data) as? [String],
                  let first = arr.first,
                  !first.isEmpty {
            return first
        }

        return "\(fallback) (HTTP \(result.code))"
    }
}
