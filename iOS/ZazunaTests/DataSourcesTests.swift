//
//  DataSourcesTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct DataSourcesTests {
    @Test func thePermissionCanBeWithdrawnWithoutPremium() async throws {
        let server = AIServer(quota: quota(hasConsent: true))
        var saved: [Bool] = []
        let usage = try Usage.withAI(server, saveConsent: { isGiven in
            saved.append(isGiven)
            server.answerQuota(with: quota(hasConsent: isGiven))
        })
        usage.purchases.testTier = .free
        let viewModel = usage.run { DataSourcesViewModel() }
        
        #expect(!viewModel.canWithdraw)
        
        usage.run { viewModel.appeared() }
        await until { viewModel.canWithdraw }
        await usage.run { await viewModel.withdraw() }
        
        #expect(saved == [false])
        #expect(!viewModel.canWithdraw)
        #expect(viewModel.errorMessage == nil)
    }
    
    @Test func thePermissionIsRememberedUntilTheAccountLeaves() async throws {
        let usage = try Usage.withAI(AIServer(quota: quota(hasConsent: true)))
        usage.run { usage.ai.loadQuota() }
        await until { usage.ai.hasConsent }
        
        let later = try Usage(relaunching: usage)
        
        #expect(later.ai.quota == nil)
        #expect(later.ai.hasConsent)
        
        later.ai.reset()
        
        #expect(!later.ai.hasConsent)
        #expect(try !Usage(relaunching: usage).ai.hasConsent)
    }
    
    @Test func aFailedWithdrawalSaysSoAndChangesNothing() async throws {
        let usage = try Usage.withAI(AIServer(quota: quota(hasConsent: true)), saveConsent: { _ in throw URLError(.timedOut) })
        let viewModel = usage.run { DataSourcesViewModel() }
        usage.run { viewModel.appeared() }
        await until { viewModel.canWithdraw }
        
        await usage.run { await viewModel.withdraw() }
        
        #expect(viewModel.canWithdraw)
        #expect(viewModel.errorMessage != nil)
        #expect(!viewModel.isWithdrawing)
    }
}

// MARK: - Support
extension DataSourcesTests {
    private func quota(hasConsent: Bool) -> AIServer.Reply {
        .json(200, #"{"ok":true,"quota":{"plan":"premium","enabled":true,"consent":\#(hasConsent),"tasks":["chat"]}}"#)
    }
}
