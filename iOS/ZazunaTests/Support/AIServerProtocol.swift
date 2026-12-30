//
//  AIServerProtocol.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

final class AIServerProtocol: URLProtocol, @unchecked Sendable {
    static let header = "X-AI-Server-ID"
    
    private static let lock = NSLock()
    nonisolated(unsafe) private static var servers: [String: AIServer] = [:]
    
    private var isStopped = false
    
    static func register(_ server: AIServer) {
        lock.withLock { servers[server.id] = server }
    }
    
    override class func canInit(with request: URLRequest) -> Bool {
        true
    }
    
    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }
    
    override func startLoading() {
        let id = request.value(forHTTPHeaderField: Self.header) ?? ""
        let server = Self.lock.withLock { Self.servers[id] }
        deliver(server?.next(for: body()) ?? .broken)
    }
    
    override func stopLoading() {
        Self.lock.withLock { isStopped = true }
    }
    
    private func deliver(_ reply: AIServer.Reply) {
        guard !Self.lock.withLock({ isStopped }) else { return }
        
        switch reply {
        case .json(let status, let text):
            let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(text.utf8))
            client?.urlProtocolDidFinishLoading(self)
        case .error(let error):
            client?.urlProtocol(self, didFailWithError: error)
        case .held(let gate, let reply):
            Task {
                await gate.pass()
                deliver(reply)
            }
        }
    }
    
    private func body() -> Data {
        if let body = request.httpBody {
            return body
        }
        guard let stream = request.httpBodyStream else { return Data() }
        
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4_096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            data.append(buffer, count: count)
        }
        return data
    }
}
