//
//  ImportPartReader.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
final class ImportPartReader {
    private var callIDs: [UUID: String] = [:]
    
    private let ai = AIManager.shared
    private let attemptLimit = 2
    private let shortShare = 0.6
    private let shortMinimum = 5
    
    func read(_ request: ImportPartRequest) async throws(AIFailure) -> ImportPartAnswer {
        let part = request.part
        var body = try await Self.body(of: request, callID: callIDs[part.id] ?? part.callID)
        var best: ImportPartAnswer?
        var attempts = 0
        
        while attempts < attemptLimit, !Task.isCancelled {
            attempts += 1
            do {
                let answer = try await ai.send(body, as: ImportPartAnswer.self, policy: .importPart, refreshesQuota: false).result
                if best.map({ count(answer) > count($0) }) ?? true {
                    best = answer
                }
                guard isShort(answer, for: part) else { break }
            } catch {
                if attempts < attemptLimit, error.code.needsNewCallID {
                    let fresh = UUID().uuidString.lowercased()
                    callIDs[part.id] = fresh
                    body = try await Self.body(of: request, callID: fresh)
                    continue
                }
                guard best != nil else { throw error }
                break
            }
        }
        
        guard let best else { throw AIFailure(.cancelled) }
        return best
    }
    
    private func count(_ answer: ImportPartAnswer) -> Int {
        answer.transactions.count + answer.skipped.count + answer.subscriptions.count
    }
    
    private func isShort(_ answer: ImportPartAnswer, for part: ImportPart) -> Bool {
        part.expected >= shortMinimum && Double(count(answer)) < Double(part.expected) * shortShare
    }
    
    nonisolated private static func body(of request: ImportPartRequest, callID: String) async throws(AIFailure) -> Data {
        do {
            return try await OffMain.run { try request.body(callID: callID) }
        } catch {
            throw AIFailure(.badRequest)
        }
    }
}
