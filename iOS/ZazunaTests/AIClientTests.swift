//
//  AIClientTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@Suite(.timeLimit(.minutes(5)))
struct AIClientTests {
    private let endpoint = URL(string: "https://example.invalid/functions/v1/ai")!
    private let receiptBody = Data(#"{"v":1,"task":"receipt"}"#.utf8)
    private let success = #"{"ok":true,"call_id":"c","attempt":1,"result":{"kind":"receipt","merchant":"Fix Price","total":"970.00","currency":"RUB","date":"2026-12-06","category":2,"unsure":["date"],"choices":[]},"quota":{"group":"quick","used":3,"limit":5,"resets_at":"2026-12-10T00:00:00+00:00"}}"#
    
    @Test func successDecodesTheResultAndQuota() async throws {
        let stub = Stub([.json(200, success)])
        let envelope = try await client(stub).send(receiptBody, policy: .task, as: ReceiptScan.self)
        
        #expect(envelope.result.merchant == "Fix Price")
        #expect(envelope.result.total == "970.00")
        #expect(envelope.result.unsure == [.date])
        #expect(envelope.quota?.used == 3)
        #expect(envelope.quota?.resetsAt == AIClient.date(from: "2026-12-10T00:00:00Z"))
        #expect(stub.requests.count == 1)
        #expect(stub.requests.first?.value(forHTTPHeaderField: "Authorization") == "Bearer token-0")
        #expect(stub.requests.first?.value(forHTTPHeaderField: "apikey") == "key")
        #expect(stub.requests.first?.value(forHTTPHeaderField: "x-region") == "eu-west-1")
    }
    
    @Test func inProgressIsPolledWithTheSameBytes() async throws {
        let stub = Stub([.json(409, #"{"ok":false,"code":"in_progress","retry_after":3}"#), .json(200, success)])
        let sleeps = Recorder<Duration>()
        let envelope = try await client(stub, sleeps: sleeps).send(receiptBody, policy: .task, as: ReceiptScan.self)
        
        #expect(envelope.result.currency == "RUB")
        #expect(stub.bodies == [receiptBody, receiptBody])
        #expect(sleeps.values == [.seconds(3)])
    }
    
    @Test func oneUnauthorizedRefreshesTheToken() async throws {
        let stub = Stub([.json(401, #"{"ok":false,"code":"unauthorized"}"#), .json(200, success)])
        let tokens = Recorder<Bool>()
        _ = try await client(stub, tokens: tokens).send(receiptBody, policy: .task, as: ReceiptScan.self)
        
        #expect(tokens.values == [false, true])
    }
    
    @Test func aGatewayUnauthorizedWithoutEnvelopeStopsAfterOneRefresh() async {
        let stub = Stub([.text(401, "Invalid JWT"), .text(401, "Invalid JWT")])
        let failure = await failure(of: client(stub))
        
        #expect(failure?.code == .unauthorized)
        #expect(stub.requests.count == 2)
    }
    
    @Test func transientFailuresGetOneResend() async {
        let stub = Stub([.json(503, #"{"ok":false,"code":"ai_busy"}"#), .json(503, #"{"ok":false,"code":"ai_busy"}"#)])
        let failure = await failure(of: client(stub))
        
        #expect(failure?.code == .aiBusy)
        #expect(stub.requests.count == 2)
    }
    
    @Test func platformErrorsWithoutEnvelopeAreServerFailures() async {
        let stub = Stub([.text(546, "<html>"), .json(200, success)])
        let envelope = try? await client(stub).send(receiptBody, policy: .task, as: ReceiptScan.self)
        
        #expect(envelope?.result.merchant == "Fix Price")
        #expect(stub.requests.count == 2)
    }
    
    @Test func networkErrorsAreOffline() async {
        let stub = Stub([.error(URLError(.notConnectedToInternet)), .error(URLError(.networkConnectionLost))])
        let failure = await failure(of: client(stub))
        
        #expect(failure?.code == .offline)
        #expect(stub.requests.count == 2)
    }
    
    @Test func limitsStopAtOnceWithTheirDates() async {
        let stub = Stub([.json(429, #"{"ok":false,"code":"limit","plan":"premium","used":5,"limit":5,"resets_at":"2026-12-10T00:00:00+00:00"}"#)])
        let failure = await failure(of: client(stub))
        
        #expect(failure?.code == .limit)
        #expect(failure?.plan == "premium")
        #expect(failure?.resetsAt == AIClient.date(from: "2026-12-10T00:00:00Z"))
        #expect(stub.requests.count == 1)
    }
    
    @Test func rateWaitsAreTooLongToRetry() async {
        let stub = Stub([.json(429, #"{"ok":false,"code":"rate","retry_after":60}"#)])
        let failure = await failure(of: client(stub))
        
        #expect(failure?.code == .rate)
        #expect(failure?.retryAfter == 60)
        #expect(stub.requests.count == 1)
    }
    
    @Test func unknownCodesFallBackByStatus() async {
        let stub = Stub([.json(402, #"{"ok":false,"code":"something_new"}"#)])
        let failure = await failure(of: client(stub))
        
        #expect(failure?.code == .noPlan)
    }
    
    @Test func quotaDecodesEveryGroup() async throws {
        let body = #"{"ok":true,"quota":{"plan":"ultra","enabled":true,"tasks":["receipt"],"quick":{"used":2,"limit":10,"resets_at":"2026-12-10T00:00:00+00:00"},"import":{"used":0,"limit":5,"resets_at":"2027-01-01T00:00:00+00:00"},"chat":null,"money":{"available":true,"resets_at":"2027-01-01T00:00:00+00:00"}}}"#
        let quota = try await client(Stub([.json(200, body)])).quota()
        
        #expect(quota.plan == "ultra")
        #expect(quota.isEnabled)
        #expect(quota.tasks == ["receipt"])
        #expect(quota.quick?.left == 8)
        #expect(quota.imports?.limit == 5)
        #expect(quota.chat == nil)
        #expect(quota.money?.isAvailable == true)
    }
    
    @Test func onlyAClearWordMeansPermission() async throws {
        let given = try await client(Stub([.json(200, #"{"ok":true,"quota":{"consent":true}}"#)])).quota()
        let missing = try await client(Stub([.json(200, #"{"ok":true,"quota":{"enabled":true}}"#)])).quota()
        
        #expect(given.hasConsent)
        #expect(!missing.hasConsent)
    }
    
    @Test func datesParseWithAndWithoutFractions() {
        #expect(AIClient.date(from: "2026-12-10T00:00:00+00:00") != nil)
        #expect(AIClient.date(from: "2026-12-10T00:00:00Z") != nil)
        #expect(AIClient.date(from: "2026-12-10T12:30:15.123Z") != nil)
        #expect(AIClient.date(from: "tomorrow") == nil)
    }
    
    private func client(_ stub: Stub, tokens: Recorder<Bool> = Recorder(), sleeps: Recorder<Duration> = Recorder()) -> AIClient {
        AIClient(
            endpoint: endpoint,
            apiKey: "key",
            session: stub.session,
            token: { refresh in
                tokens.append(refresh)
                return "token-\(tokens.values.count - 1)"
            },
            sleep: { sleeps.append($0) }
        )
    }
    
    private func failure(of client: AIClient) async -> AIFailure? {
        do {
            _ = try await client.send(receiptBody, policy: .task, as: ReceiptScan.self)
            return nil
        } catch {
            return error
        }
    }
}

private final class Stub: @unchecked Sendable {
    enum Reply {
        case json(Int, String)
        case text(Int, String)
        case error(URLError)
    }
    
    let id = UUID().uuidString
    
    private var replies: [Reply]
    private var seen: [URLRequest] = []
    private var payloads: [Data] = []
    private let lock = NSLock()
    
    var requests: [URLRequest] {
        lock.withLock { seen }
    }
    
    var bodies: [Data] {
        lock.withLock { payloads }
    }
    
    var session: URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        configuration.httpAdditionalHeaders = [StubProtocol.header: id]
        return URLSession(configuration: configuration)
    }
    
    init(_ replies: [Reply]) {
        self.replies = replies
        StubProtocol.register(self)
    }
    
    func next(for request: URLRequest) -> Reply {
        lock.withLock {
            seen.append(request)
            payloads.append(StubProtocol.body(of: request))
            return replies.isEmpty ? .error(URLError(.badServerResponse)) : replies.removeFirst()
        }
    }
}

private final class StubProtocol: URLProtocol, @unchecked Sendable {
    static let header = "X-Stub-ID"
    
    private static let lock = NSLock()
    nonisolated(unsafe) private static var stubs: [String: Stub] = [:]
    
    static func register(_ stub: Stub) {
        lock.withLock { stubs[stub.id] = stub }
    }
    
    static func body(of request: URLRequest) -> Data {
        if let body = request.httpBody {
            return body
        }
        guard let stream = request.httpBodyStream else { return Data() }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            data.append(buffer, count: count)
        }
        return data
    }
    
    override class func canInit(with request: URLRequest) -> Bool {
        true
    }
    
    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }
    
    override func startLoading() {
        let id = request.value(forHTTPHeaderField: Self.header) ?? ""
        guard let stub = Self.lock.withLock({ Self.stubs[id] }) else {
            client?.urlProtocol(self, didFailWithError: URLError(.unknown))
            return
        }
        switch stub.next(for: request) {
        case .json(let status, let body):
            respond(status: status, type: "application/json", body: body)
        case .text(let status, let body):
            respond(status: status, type: "text/plain", body: body)
        case .error(let error):
            client?.urlProtocol(self, didFailWithError: error)
        }
    }
    
    override func stopLoading() {}
    
    private func respond(status: Int, type: String, body: String) {
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": type])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}
