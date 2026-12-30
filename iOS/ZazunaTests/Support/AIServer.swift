//
//  AIServer.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

final class AIServer: @unchecked Sendable {
    indirect enum Reply: Sendable {
        case json(Int, String)
        case error(URLError)
        case held(Gate, Reply)
    }
    
    let id = UUID().uuidString
    
    private var replies: [Reply]
    private var parts: [String: [Reply]]
    private var bodies: [Data] = []
    private var quota: Reply
    private let lock = NSLock()
    
    var sent: [Data] {
        lock.withLock { bodies }
    }
    
    var calls: [AICall] {
        sent.compactMap { AICall($0) }.filter { !$0.isQuota }
    }
    
    var client: AIClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [AIServerProtocol.self]
        configuration.httpAdditionalHeaders = [AIServerProtocol.header: id]
        return AIClient(
            endpoint: URL(string: "https://example.invalid/functions/v1/ai")!,
            apiKey: "key",
            session: URLSession(configuration: configuration),
            token: { _ in "token" },
            sleep: { _ in }
        )
    }
    
    init(_ replies: [Reply] = [], parts: [String: [Reply]] = [:], quota: Reply = .broken) {
        self.replies = replies
        self.parts = parts
        self.quota = quota
        AIServerProtocol.register(self)
    }
    
    func answerQuota(with reply: Reply) {
        lock.withLock { quota = reply }
    }
    
    func next(for body: Data) -> Reply {
        let call = AICall(body)
        
        return lock.withLock {
            bodies.append(body)
            guard call?.isQuota != true else { return quota }
            guard let name = parts.keys.first(where: { call?.isPart(named: $0) == true }) else { return replies.isEmpty ? .broken : replies.removeFirst() }
            
            return parts[name]?.isEmpty == false ? parts[name]!.removeFirst() : .broken
        }
    }
}

extension AIServer.Reply {
    static let broken = AIServer.Reply.error(URLError(.badServerResponse))
    static let offline = AIServer.Reply.error(URLError(.notConnectedToInternet))
    static let greeting = plan(text: "Hello!")
    static let search = plan(#"{"op":"search","intent":"explain"}"#)
    
    static func result(_ json: String) -> AIServer.Reply {
        .json(200, #"{"ok":true,"result":"# + json + "}")
    }
    
    static func plan(_ ops: String..., text: String = "") -> AIServer.Reply {
        result(#"{"ops":["# + ops.joined(separator: ",") + #"],"text":""# + text + #""}"#)
    }
    
    static func words(_ text: String) -> AIServer.Reply {
        result(#"{"text":""# + text + #"","points":[]}"#)
    }
    
    static func refused(_ code: AIFailureCode, _ status: Int = 409) -> AIServer.Reply {
        .json(status, #"{"ok":false,"code":""# + code.rawValue + #""}"#)
    }
}
