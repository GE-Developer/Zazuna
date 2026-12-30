//
//  DeveloperScreenTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct DeveloperScreenTests {
    private let usage: Usage
    private let password = "right password"
    private let wrongPassword = AIServer.Reply.refused(.denied, 403)
    
    init() throws {
        usage = try Usage()
    }
    
    // MARK: - Lock
    
    @Test func theRightPasswordOpensTheList() async throws {
        let (screen, server) = made([answer()])
        
        #expect(!screen.canUnlock)
        await unlock(screen)
        
        #expect(screen.report?.registered == "2")
        #expect(screen.report?.subscribed == "1")
        #expect(screen.people.map { $0.title } == ["Anna", "boris@\u{200B}example.\u{200B}com"])
        #expect(screen.report?.openAI.value?.full == "≈ $8.60")
        #expect(screen.password.isEmpty)
        #expect(screen.message == nil)
        #expect(!screen.isChecking)
        #expect(server.sent.count == 1)
        #expect(try fields(server.sent.first) == ["password": password])
    }
    
    @Test func aWrongPasswordIsSentOnce() async {
        let (screen, server) = made([wrongPassword, answer()])
        
        await unlock(screen)
        
        #expect(screen.report == nil)
        #expect(screen.message == "Wrong password")
        #expect(screen.password.isEmpty)
        #expect(server.sent.count == 1)
        
        await unlock(screen)
        
        #expect(screen.report != nil)
        #expect(screen.message == nil)
    }
    
    @Test func theLimitAndTheNetworkAreTold() async {
        let limit = AIServer.Reply.json(429, #"{"ok":false,"code":"attempts","resets_at":"2026-11-28T15:35:01+00:00"}"#)
        let (screen, server) = made([limit, .offline, .offline, .broken])
        
        await unlock(screen)
        #expect(screen.message?.hasPrefix("Too many attempts. Try again after") == true)
        #expect(server.sent.count == 1)
        
        await unlock(screen)
        #expect(screen.message == "No connection. Try again.")
        #expect(screen.password == password)
        #expect(screen.canUnlock)
        
        await unlock(screen)
        #expect(screen.message == "The server didn't answer. Try again.")
        #expect(screen.errorMessage == nil)
    }
    
    @Test func anAnswerAfterTheLockIsIgnored() async {
        let gate = Gate()
        let (screen, _) = made([.held(gate, answer())])
        
        let check = Task { await unlock(screen) }
        await gate.waitUntilReached()
        #expect(screen.isChecking)
        
        screen.lock()
        gate.open()
        await check.value
        
        #expect(screen.report == nil)
        #expect(screen.message == nil)
        #expect(!screen.isChecking)
    }
    
    @Test func aLongAbsenceLocksTheScreen() async {
        let (screen, _) = made([answer()])
        await unlock(screen)
        
        leave(screen, minutes: 1)
        #expect(screen.report != nil)
        
        leave(screen, minutes: 6)
        #expect(screen.report == nil)
    }
    
    // MARK: - Refresh
    
    @Test func aRefreshSendsTheKeptPassword() async {
        let (screen, server) = made([answer(), answer(spent: "12")])
        await unlock(screen)
        
        await usage.run { await screen.refresh() }
        
        #expect(screen.report?.openAI.value?.full == "≈ $8.00")
        #expect(server.sent.count == 2)
        #expect(Set(server.sent).count == 1)
    }
    
    @Test func aFailedRefreshKeepsTheRows() async {
        let (screen, _) = made([answer(), .offline, .offline])
        await unlock(screen)
        
        await usage.run { await screen.refresh() }
        
        #expect(screen.people.count == 2)
        #expect(screen.errorTitle == "Couldn't Update")
        #expect(screen.errorMessage == "No connection. Try again.")
        #expect(screen.message == nil)
    }
    
    @Test func aRefusedRefreshLocksTheScreen() async {
        let (screen, _) = made([answer(), wrongPassword])
        await unlock(screen)
        
        await usage.run { await screen.refresh() }
        
        #expect(screen.report == nil)
        #expect(screen.message == "Wrong password")
        #expect(screen.errorMessage == nil)
    }
    
    // MARK: - People
    
    @Test func aPersonKeepsThePlaceAmongTheSubscribed() async {
        let (screen, _) = made([answer(payerCost: "0", otherCost: "3")])
        await unlock(screen)
        
        #expect(screen.people.map { $0.title } == ["boris@\u{200B}example.\u{200B}com", "Anna"])
        
        screen.isSubscribedOnly = true
        
        #expect(screen.people.map { $0.title } == ["Anna"])
        #expect(screen.people.map { $0.place } == ["2"])
    }
    
    // MARK: - Balance
    
    @Test func onlyASensibleBalanceCanBeSaved() {
        let (screen, _) = made([])
        
        for (text, isSensible) in [("", false), ("abc", false), ("0", true), ("20.5", true), ("100000", true), ("100001", false)] {
            screen.balance.text = text
            #expect(screen.canSaveBalance == isSensible, "\(text)")
        }
    }
    
    @Test func theBalanceGoesWithThePassword() async throws {
        let (screen, server) = made([answer(balance: "null", spent: "null"), answer(balance: "20.5", spent: "0")])
        await unlock(screen)
        #expect(screen.report?.openAI.isInvitation == true)
        
        await save("20.5", on: screen)
        
        #expect(try fields(server.sent.last) == ["password": password, "balance_usd": "20.5"])
        #expect(screen.report?.openAI.value?.full == "≈ $20.50")
        #expect(screen.errorMessage == nil)
        #expect(!screen.isSaving)
    }
    
    @Test func aBalanceThatWasNotSavedIsTold() async {
        let (screen, _) = made([answer(), answer(problem: #""unavailable""#), .offline, .offline])
        await unlock(screen)
        
        await save("20", on: screen)
        #expect(screen.errorTitle == "Couldn't Save")
        #expect(screen.errorMessage == "OpenAI didn't answer")
        
        await save("20", on: screen)
        #expect(screen.errorTitle == "Couldn't Save")
        #expect(screen.errorMessage == "No connection. Try again.")
        #expect(screen.report != nil)
    }
    
    @Test func aSlowRefreshDoesNotReplaceTheSavedBalance() async {
        let gate = Gate()
        let (screen, _) = made([answer(), .held(gate, answer()), answer(balance: "50", spent: "0")])
        await unlock(screen)
        
        let refresh = Task { await usage.run { await screen.refresh() } }
        await gate.waitUntilReached()
        await save("50", on: screen)
        gate.open()
        await refresh.value
        
        #expect(screen.report?.openAI.value?.full == "≈ $50.00")
    }
    
    // MARK: - Helpers
    
    private func made(_ replies: [AIServer.Reply]) -> (DeveloperViewModel, AIServer) {
        let server = AIServer(replies)
        return (usage.run { DeveloperViewModel(client: server.client) }, server)
    }
    
    private func unlock(_ screen: DeveloperViewModel) async {
        screen.password = password
        await usage.run { await screen.unlock() }
    }
    
    private func leave(_ screen: DeveloperViewModel, minutes: Double) {
        usage.run { screen.sceneChanged(isBackground: true) }
        usage.run(at: Usage.now.addingTimeInterval(minutes * 60)) { screen.sceneChanged(isBackground: false) }
    }
    
    private func save(_ balance: String, on screen: DeveloperViewModel) async {
        screen.enterBalance()
        screen.balance.text = balance
        await usage.run { await screen.saveBalance() }
    }
    
    private func fields(_ body: Data?) throws -> [String: String] {
        let json = try JSONSerialization.jsonObject(with: try #require(body)) as? [String: Any]
        return try #require(json).mapValues { "\($0)" }
    }
    
    private func answer(balance: String = "20", spent: String = "11.4", problem: String = "null", payerCost: String = "1.2", otherCost: String = "0") -> AIServer.Reply {
        .result(#"""
        {"people":[
        {"id":"6f1f3f0e-0000-4000-8000-000000000001","name":"Anna","email":"anna@example.com","created_at":"2026-12-12T10:00:00+00:00",
        "plan":"ultra","expires_at":"2027-12-23T10:00:00+00:00","tokens":402000,"cost_usd":\#(payerCost)},
        {"id":"6f1f3f0e-0000-4000-8000-000000000002","name":null,"email":"boris@example.com","created_at":"2026-12-13T10:00:00+00:00",
        "plan":null,"expires_at":null,"tokens":0,"cost_usd":\#(otherCost)}
        ],"people_count":2,"subscribed_count":1,"tokens":402000,"cost_usd":1.2,
        "openai":{"balance_usd":\#(balance),"balance_at":"2026-12-23T10:00:00+00:00","spent_usd":\#(spent),"problem":\#(problem),"is_refused":false}}
        """#)
    }
}
