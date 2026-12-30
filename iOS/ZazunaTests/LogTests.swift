//
//  LogTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import OSLog
import Testing

@Suite(.timeLimit(.minutes(5)))
struct LogTests {
    private struct PrivateFailure: Error {
        let email: String
    }
    
    @Test func theCodeNamesTheErrorWithoutItsDetails() throws {
        let own = try #require(Log.code(of: PrivateFailure(email: "anna@example.com")))
        
        #expect(own.hasSuffix("PrivateFailure 1"))
        #expect(Log.code(of: CocoaError(.fileWriteOutOfSpace)) == "NSCocoaErrorDomain 640")
        #expect(Log.code(of: URLError(.timedOut)) == "NSURLErrorDomain -1001")
    }
    
    @Test func aServerRefusalIsNamedByTheServersCode() throws {
        let unnamed = try #require(Log.code(of: SyncRefused(code: nil, details: "anna@example.com")))
        
        #expect(Log.code(of: SyncRefused(code: "42501", details: "anna@example.com")) == "42501")
        #expect(unnamed.hasSuffix("SyncRefused 1"))
    }
    
    @Test func aCancelledTaskIsNotAFailure() {
        #expect(Log.code(of: CancellationError()) == nil)
    }
    
    @Test func anAttemptGivesTheValueOrNothing() async {
        #expect(Log.imports.attempt("Test attempt") { try number(of: "7") } == 7)
        #expect(Log.imports.attempt("Test attempt") { try number(of: "seven") } == nil)
        #expect(await Log.assistant.attempt("Test attempt") { try await loadedNumber(of: "8") } == 8)
        #expect(await Log.assistant.attempt("Test attempt") { try await loadedNumber(of: "eight") } == nil)
    }
    
    @Test func theSystemLogKeepsTheDetailsPrivate() throws {
        let start = Date.now
        Log.account.failure("Test details", PrivateFailure(email: "anna@example.com"))
        Log.sync.failure("Test details", PrivateFailure(email: "anna@example.com"), code: "42501")
        
        let entries = try entries(of: "Test details", since: start)
        
        #expect(Set(entries.map { $0.category }) == ["account", "sync"])
        #expect(entries.allSatisfy { $0.level == .error && $0.formatString.hasSuffix(" %{private}s") })
        #expect(entries.contains { $0.composedMessage.hasPrefix("Test details: 42501 ") })
    }
    
    private func number(of text: String) throws -> Int {
        guard let number = Int(text) else { throw CocoaError(.formatting) }
        return number
    }
    
    private func loadedNumber(of text: String) async throws -> Int {
        await Task.yield()
        return try number(of: text)
    }
    
    private func entries(of event: String, since start: Date) throws -> [OSLogEntryLog] {
        let log = try OSLogStore(scope: .currentProcessIdentifier)
        let predicate = NSPredicate(format: "subsystem == %@ AND composedMessage BEGINSWITH %@", "com.ge-developer.zazuna", event)
        return try log.getEntries(at: log.position(date: start), matching: predicate).compactMap { $0 as? OSLogEntryLog }
    }
}
