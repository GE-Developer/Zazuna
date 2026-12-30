//
//  ExportScreenTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct ExportScreenTests {
    @Test func aFileSwitchedOffStaysOffOnTheNextVisit() throws {
        let usage = try filled()
        
        usage.run {
            let screen = ExportViewModel()
            
            #expect(ExportSection.allCases.map { screen.isAvailable($0) } == [true, false, false, true, true])
            #expect(on(screen) == [.payments, .goals, .debts])
            #expect(screen.fileItems.map(\.count) == [1, 1, 1])
            
            screen.set(.goals, isOn: false)
            let next = ExportViewModel()
            
            #expect(on(next) == [.payments, .debts])
            #expect(next.files.count == 2)
            
            next.set(.payments, isOn: false)
            next.set(.debts, isOn: false)
            #expect(!next.canShare)
            
            next.set(.goals, isOn: true)
            #expect(on(ExportViewModel()) == [.goals])
        }
    }
    
    @Test func theFilesFollowTheRecordsWhileTheScreenIsOpen() async throws {
        let usage = try filled()
        let screen = usage.run { ExportViewModel() }
        let before = try await usage.run { try await texts(of: screen) }
        let trip = try #require(usage.goals.goals.first)
        let loan = try #require(usage.debts.debts.first)
        
        _ = try usage.payment("Spotify", 199, first: "2026-10-06")
        try usage.moves.save(GoalMove(goalID: trip.id, amount: 500, currencyCode: "RUB", day: Fixture.day("2026-11-20")))
        try usage.debts.save(DebtPayment(debtID: loan.id, amount: 500, currencyCode: "RUB", day: Fixture.day("2026-11-20")))
        let after = try await usage.run { try await texts(of: screen) }
        
        #expect(before.map { CSV.rows($0).count } == [2, 2, 2])
        #expect(after.map { CSV.rows($0).count } == [3, 3, 2])
        #expect(after.last != before.last)
    }
    
    // MARK: - Helpers
    
    private func filled() throws -> Usage {
        let usage = try Usage()
        _ = try usage.payment("Netflix", 799, first: "2026-10-05")
        _ = try usage.goal("Отпуск", saved: 1_000)
        _ = try usage.debt("Кредит", 9_000)
        return usage
    }
    
    private func on(_ screen: ExportViewModel) -> [ExportSection] {
        ExportSection.allCases.filter { screen.isOn($0) }
    }
    
    private func texts(of screen: ExportViewModel) async throws -> [String] {
        var texts: [String] = []
        
        for file in screen.files {
            texts.append(try await file.text())
        }
        
        return texts
    }
}
