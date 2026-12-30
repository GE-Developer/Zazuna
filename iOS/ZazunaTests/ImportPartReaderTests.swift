//
//  ImportPartReaderTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct ImportPartReaderTests {
    private let part = ImportPart(id: UUID(), file: 0, pages: 1, text: "Rows", images: [], rows: Set(1...10), expected: 10, overlapsPrevious: false, span: 1...10)
    
    @Test func aNetworkFailureKeepsTheCallID() async throws {
        let server = AIServer([.offline, .offline, answer(rows: 10)])
        let (usage, reader) = try made(server)
        
        #expect(await failure(of: reader, in: usage) == .offline)
        #expect(try await rows(from: reader, in: usage) == 10)
        #expect(server.calls.map { $0.id } == [part.callID, part.callID, part.callID])
    }
    
    @Test(arguments: [AIFailureCode.alreadyDone, .expired, .conflict])
    func aUsedCallIDIsReplacedAndTheNewOneIsKept(_ code: AIFailureCode) async throws {
        let server = AIServer([.refused(code), .offline, .offline, answer(rows: 10)])
        let (usage, reader) = try made(server)
        
        #expect(await failure(of: reader, in: usage) == .offline)
        #expect(try await rows(from: reader, in: usage) == 10)
        
        let ids = server.calls.map { $0.id }
        try #require(ids.count == 4)
        #expect(ids[0] == part.callID)
        #expect(ids[1] != part.callID)
        #expect(Set(ids.dropFirst()).count == 1)
    }
    
    @Test func aShortAnswerIsAskedOnceMoreAndTheLongerOneIsKept() async throws {
        let server = AIServer([answer(rows: 3), answer(rows: 1), answer(rows: 10)])
        let (usage, reader) = try made(server)
        
        #expect(try await rows(from: reader, in: usage) == 3)
        #expect(server.calls.map { $0.id } == [part.callID, part.callID])
    }
    
    @Test func aFailedRepeatDoesNotLoseTheShortAnswer() async throws {
        let server = AIServer([answer(rows: 3), .refused(.budget, 429), answer(rows: 10)])
        let (usage, reader) = try made(server)
        
        #expect(try await rows(from: reader, in: usage) == 3)
        #expect(server.calls.count == 2)
    }
    
    // MARK: - Helpers
    
    private func made(_ server: AIServer) throws -> (usage: Usage, reader: ImportPartReader) {
        let usage = try Usage.withAI(server)
        return (usage, usage.run { ImportPartReader() })
    }
    
    private func rows(from reader: ImportPartReader, in usage: Usage) async throws -> Int {
        let context = AIContext(language: "en", today: "2026-11-28", categories: [])
        let file = ImportFile(name: "a.csv", kind: .table, hash: "a", content: .tables([]))
        let request = ImportPartRequest(part: part, file: file, parent: "parent", statement: AIStatement(), context: context)
        return try await usage.run { try await reader.read(request).skipped.count }
    }
    
    private func failure(of reader: ImportPartReader, in usage: Usage) async -> AIFailureCode? {
        do {
            _ = try await rows(from: reader, in: usage)
            return nil
        } catch {
            return (error as? AIFailure)?.code
        }
    }
    
    private func answer(rows: Int) -> AIServer.Reply {
        let skipped = (1...rows).map { #"{"row":\#($0),"image":-1,"reason":"other"}"# }.joined(separator: ",")
        return .result(#"{"transactions":[],"subscriptions":[],"skipped":["# + skipped + #"],"totals":[]}"#)
    }
}
