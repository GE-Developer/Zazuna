//
//  ImportSessionTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct ImportSessionTests {
    private let names = ["Alpha", "Bravo", "Charlie", "Delta", "Echo"]
    
    // MARK: - Failed parts
    
    @Test func aFailedPartIsReadAgainAlone() async throws {
        let server = AIServer([probe(of: 2)], parts: ["Alpha": [rows("Alpha")], "Bravo": [.refused(.aiFailed, 502), .refused(.aiFailed, 502), rows("Bravo")]])
        let (usage, session) = try await opened(2, server)
        
        await read(session, in: usage)
        
        #expect(notes(session) == ["Alpha"])
        #expect(session.failedParts.map { $0.file } == [1])
        
        usage.run { session.retryAll() }
        await until { session.phase == .review }
        
        #expect(notes(session) == ["Alpha", "Bravo"])
        #expect(session.failedParts.isEmpty)
        #expect(server.calls.filter { $0.task == "import_probe" }.count == 1)
        #expect(calls("Alpha", server).count == 1)
        #expect(calls("Bravo", server).count == 3)
        #expect(Set(calls("Bravo", server).map { $0.id }).count == 1)
    }
    
    @Test func anAccountWideErrorSendsNoMoreParts() async throws {
        let gate = Gate()
        let server = AIServer([probe(of: 5)], parts: [
            "Alpha": [.refused(.budget, 429)],
            "Bravo": [.held(gate, rows("Bravo"))],
            "Charlie": [.held(gate, rows("Charlie"))],
            "Delta": [rows("Delta")],
            "Echo": [rows("Echo")]
        ])
        let (usage, session) = try await opened(5, server)
        
        await start(session, in: usage, untilFailed: .budget)
        gate.open()
        await until { session.phase == .review }
        
        #expect(notes(session) == ["Bravo", "Charlie"])
        #expect(session.isStopped)
        #expect(session.failedParts.map { $0.file } == [0, 3, 4])
        #expect(session.runner.alert?.message == L10n("Import.stopped.budget"))
        #expect(calls("Delta", server).isEmpty)
        #expect(calls("Echo", server).isEmpty)
    }
    
    @Test func anOfflinePartDoesNotRestartAStoppedImport() async throws {
        let gate = Gate()
        let server = AIServer([probe(of: 5)], parts: [
            "Alpha": [.refused(.budget, 429)],
            "Bravo": [.held(gate, .offline), .offline],
            "Charlie": [.held(gate, .offline), .offline],
            "Delta": [rows("Delta")],
            "Echo": [rows("Echo")]
        ])
        let (usage, session) = try await opened(5, server)
        
        await start(session, in: usage, untilFailed: .budget)
        gate.open()
        await until { session.phase == .review }
        
        #expect(session.isStopped)
        #expect(session.drafts.isEmpty)
        #expect(session.runner.alert?.message == L10n("Import.stopped.budget"))
        #expect(calls("Delta", server).isEmpty)
        #expect(calls("Echo", server).isEmpty)
    }
    
    @Test func aPermissionWithdrawnOnTheWayIsAskedForAndTheImportGoesOn() async throws {
        let server = AIServer([probe(of: 2)], parts: ["Alpha": [rows("Alpha")], "Bravo": [.refused(.consentRequired, 403), rows("Bravo")]])
        let (usage, session) = try await opened(2, server)
        
        usage.run { session.start() }
        await until { session.runner.consent.isPresented }
        
        #expect(session.phase == .review)
        #expect(notes(session) == ["Alpha"])
        #expect(session.runner.alert == nil)
        
        await usage.run { await session.runner.consent.allow() }
        usage.run { session.runner.consent.closed() }
        await until { session.failedParts.isEmpty && session.phase == .review }
        
        #expect(notes(session) == ["Alpha", "Bravo"])
        #expect(Set(calls("Bravo", server).map { $0.id }).count == 1)
    }
    
    // MARK: - Stop
    
    @Test func aStoppedImportGoesOnWithTheSameCalls() async throws {
        let gates = names.prefix(3).map { _ in Gate() }
        let server = AIServer([probe(of: 5)], parts: [
            "Alpha": [.held(gates[0], rows("Alpha")), rows("Alpha")],
            "Bravo": [.held(gates[1], rows("Bravo")), rows("Bravo")],
            "Charlie": [.held(gates[2], rows("Charlie")), rows("Charlie")],
            "Delta": [rows("Delta")],
            "Echo": [rows("Echo")]
        ])
        let (usage, session) = try await opened(5, server)
        
        usage.run { session.start() }
        for gate in gates {
            await gate.waitUntilReached()
        }
        usage.run { session.stopReading() }
        for gate in gates {
            gate.open()
        }
        await until { session.phase == .review }
        
        #expect(session.drafts.isEmpty)
        #expect(session.parts.allSatisfy { session.states[$0.id] == .failed(.cancelled) })
        #expect(calls("Delta", server).isEmpty)
        
        usage.run { session.retryAll() }
        await until { session.phase == .review }
        
        #expect(notes(session) == Set(names))
        for name in names.prefix(3) {
            #expect(calls(name, server).count == 2)
            #expect(Set(calls(name, server).map { $0.id }).count == 1)
        }
        #expect(server.calls.filter { $0.task == "import_probe" }.count == 1)
    }
    
    @Test func stoppingWhileThePartsArePlannedReadsNothing() async throws {
        let server = AIServer([probe(of: 1), probe(of: 1)], parts: ["Alpha": [rows("Alpha"), rows("Alpha")]])
        let (usage, session) = try await opened(1, server)
        let probed = session.runner.onResult
        var wasPlanning = false
        session.runner.onResult = { answer in
            probed?(answer)
            wasPlanning = session.isPlanning
            session.stop()
        }
        
        usage.run { session.start() }
        await until { !session.runner.isReading }
        
        #expect(wasPlanning)
        #expect(!session.isPlanning)
        #expect(!session.isLocked)
        #expect(session.phase == .basket)
        
        session.runner.onResult = probed
        await read(session, in: usage)
        
        #expect(notes(session) == ["Alpha"])
        #expect(server.calls.filter { $0.task == "import_probe" }.count == 2)
        #expect(Set(server.calls.filter { $0.task == "import_probe" }.map { $0.id }).count == 1)
        #expect(calls("Alpha", server).count == 1)
    }
    
    @Test func aCancelledCheckIsRepeatedWithTheSameCall() async throws {
        let gate = Gate()
        let server = AIServer([.held(gate, probe(of: 1)), probe(of: 1)], parts: ["Alpha": [rows("Alpha")]])
        let (usage, session) = try await opened(1, server)
        
        usage.run { session.start() }
        await gate.waitUntilReached()
        usage.run { session.runner.cancel() }
        gate.open()
        
        #expect(!session.runner.isReading)
        #expect(session.phase == .basket)
        
        await read(session, in: usage)
        
        let checks = server.calls.filter { $0.task == "import_probe" }
        #expect(checks.count == 2)
        #expect(Set(checks.map { $0.id }).count == 1)
        #expect(notes(session) == ["Alpha"])
    }
    
    // MARK: - Helpers
    
    private func opened(_ count: Int, _ server: AIServer) async throws -> (usage: Usage, session: ImportSession) {
        let usage = try Usage.withAI(server)
        let session = usage.run { ImportSession() }
        let folder = try TestPlace.folder()
        let urls = try names.prefix(count).map { name in
            let url = folder.appending(path: name + ".csv")
            let lines = ["Date;Shop;Amount", "2026-11-01;\(name);-10,00"]
            try Data(lines.joined(separator: "\n").utf8).write(to: url)
            return url
        }
        
        usage.run { session.add(urls: urls) }
        await until { !session.isPreparing }
        try #require(session.files.map { $0.name } == urls.map { $0.lastPathComponent })
        return (usage, session)
    }
    
    private func read(_ session: ImportSession, in usage: Usage) async {
        usage.run { session.start() }
        await until { session.phase == .review }
    }
    
    private func start(_ session: ImportSession, in usage: Usage, untilFailed code: AIFailureCode) async {
        usage.run { session.start() }
        await until { session.states.values.contains(.failed(code)) }
    }
    
    private func notes(_ session: ImportSession) -> Set<String> {
        Set(session.drafts.compactMap { $0.spend?.note })
    }
    
    private func calls(_ name: String, _ server: AIServer) -> [AICall] {
        server.calls.filter { $0.isPart(named: name) }
    }
    
    private func probe(of count: Int) -> AIServer.Reply {
        let files = (0..<count).map { #"{"file":\#($0),"verdict":"transactions"}"# }.joined(separator: ",")
        return .result(#"{"files":["# + files + "]}")
    }
    
    private func rows(_ name: String) -> AIServer.Reply {
        .result(#"""
        {"transactions":[{"row":2,"image":-1,"date":"2026-11-01","name":"\#(name)","amount":"10.00","currency":"RUB",
         "direction":"out","kind":"purchase","pending":false,"category":-1}],"subscriptions":[],"skipped":[],"totals":[]}
        """#)
    }
}
