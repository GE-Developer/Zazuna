//
//  AIClient.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AIClient: Sendable {
    typealias TokenProvider = @Sendable (_ refresh: Bool) async throws -> String
    
    let endpoint: URL
    let apiKey: String
    let session: URLSession
    let token: TokenProvider
    let sleep: Sleeper
    
    static let protocolVersion = 1
    
    private static let region = "eu-west-1"
    private static let utcSuffix = "+00:00"
    
    init(
        endpoint: URL,
        apiKey: String,
        session: URLSession = .ai,
        token: @escaping TokenProvider,
        sleep: @escaping Sleeper = { try await Task.sleep(for: $0) }
    ) {
        self.endpoint = endpoint
        self.apiKey = apiKey
        self.session = session
        self.token = token
        self.sleep = sleep
    }
    
    static func encode<Body: Encodable>(_ body: Body) throws(AIFailure) -> Data {
        do {
            return try JSONEncoder().encode(body)
        } catch {
            throw AIFailure(.badRequest)
        }
    }
    
    static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            guard let date = date(from: text) else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: text)
            }
            return date
        }
        return decoder
    }
    
    static func date(from text: String) -> Date? {
        let normalized = text.hasSuffix(utcSuffix) ? String(text.dropLast(utcSuffix.count)) + "Z" : text
        if let date = try? Date(normalized, strategy: Date.ISO8601FormatStyle()) {
            return date
        }
        return try? Date(normalized, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true))
    }
    
    func send<Payload: Decodable & Sendable>(_ body: Data, policy: AIRetryPolicy, as payload: Payload.Type) async throws(AIFailure) -> AIEnvelope<Payload> {
        try await run(body, policy: policy) { data in
            try Self.makeDecoder().decode(AIEnvelope<Payload>.self, from: data)
        }
    }
    
    func quota() async throws(AIFailure) -> AIQuota {
        let body = try Self.encode(AIQuotaRequest(v: Self.protocolVersion, task: "quota"))
        let envelope = try await run(body, policy: .quota) { data in
            try Self.makeDecoder().decode(AIQuotaEnvelope.self, from: data)
        }
        return envelope.quota
    }
    
    // MARK: - Requests
    
    private func run<Value: Sendable>(
        _ body: Data,
        policy: AIRetryPolicy,
        decode: @escaping @Sendable (Data) throws -> Value
    ) async throws(AIFailure) -> Value {
        do {
            return try await Timeout.run(after: policy.deadline) { [self] in
                try await loop(body, policy: policy, decode: decode)
            }
        } catch let failure as AIFailure {
            throw failure
        } catch is Timeout.Expired {
            throw AIFailure(.timedOut)
        } catch {
            throw AIFailure(.cancelled)
        }
    }
    
    private func loop<Value: Sendable>(
        _ body: Data,
        policy: AIRetryPolicy,
        decode: @escaping @Sendable (Data) throws -> Value
    ) async throws -> Value {
        let clock = ContinuousClock()
        let start = clock.now
        var resends = 0
        var polls = 0
        var refreshed = false
        var refresh = false
        
        while true {
            let failure: AIFailure
            switch await attempt(body, refresh: refresh, decode: decode) {
            case .success(let value): return value
            case .failure(let error): failure = error
            }
            if Task.isCancelled || failure.code == .cancelled {
                throw AIFailure(.cancelled)
            }
            
            switch policy.next(after: failure, resends: resends, polls: polls, refreshed: refreshed, elapsed: clock.now - start) {
            case .stop:
                throw failure
            case .retry(let wait, let shouldRefresh):
                switch failure.code {
                case .inProgress: polls += 1
                case .unauthorized: refreshed = true
                default: resends += 1
                }
                refresh = shouldRefresh
                if wait > .zero {
                    try await sleep(wait)
                }
            }
        }
    }
    
    private func attempt<Value: Sendable>(
        _ body: Data,
        refresh: Bool,
        decode: @Sendable (Data) throws -> Value
    ) async -> Result<Value, AIFailure> {
        let accessToken: String
        do {
            accessToken = try await token(refresh)
        } catch {
            return .failure(Self.tokenFailure(error))
        }
        
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue(apiKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(Self.region, forHTTPHeaderField: "x-region")
        request.httpBody = body
        
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            return .failure(Self.networkFailure(error))
        }
        guard let http = response as? HTTPURLResponse else { return .failure(AIFailure(.unknown)) }
        
        if (200..<300).contains(http.statusCode) {
            do {
                return .success(try decode(data))
            } catch {
                Log.assistant.failure("Answer not read", error)
                return .failure(AIFailure(.server))
            }
        }
        if let body = try? Self.makeDecoder().decode(AIFailureBody.self, from: data), body.code != nil {
            return .failure(body.failure(status: http.statusCode))
        }
        return .failure(AIFailure(AIFailureBody.fallback(status: http.statusCode)))
    }
    
    // MARK: - Failures
    
    private static func tokenFailure(_ error: any Error) -> AIFailure {
        if error is URLError {
            return networkFailure(error)
        }
        return error is CancellationError ? AIFailure(.cancelled) : AIFailure(.unauthorized)
    }
    
    private static func networkFailure(_ error: any Error) -> AIFailure {
        if error is CancellationError {
            return AIFailure(.cancelled)
        }
        guard let error = error as? URLError else { return AIFailure(.unknown) }
        
        switch error.code {
        case .cancelled:
            return AIFailure(.cancelled)
        case .notConnectedToInternet, .networkConnectionLost, .cannotConnectToHost, .cannotFindHost,
             .dnsLookupFailed, .timedOut, .dataNotAllowed, .internationalRoamingOff, .secureConnectionFailed:
            return AIFailure(.offline)
        default:
            return AIFailure(.unknown)
        }
    }
}

extension URLSession {
    static let ai: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 160
        configuration.timeoutIntervalForResource = 300
        configuration.waitsForConnectivity = false
        configuration.urlCache = nil
        return URLSession(configuration: configuration)
    }()
}
