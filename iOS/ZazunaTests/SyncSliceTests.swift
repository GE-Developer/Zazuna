//
//  SyncSliceTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct SyncSliceTests {
    private let stamp: Int64 = 5_000 << 10
    
    private func sync(_ stack: CoreDataStack, _ transport: any SyncTransport, settings: (any SyncSettings)? = nil) async throws {
        _ = try await SyncPass(stack: stack, transport: transport, settings: settings) { true }.run()
    }
    
    private func payment(in stack: CoreDataStack, name: String) -> UUID {
        let payment = PaymentEntity(context: stack.context)
        let id = UUID()
        payment.id = id
        payment.name = name
        payment.amount = 9.99
        payment.currencyCode = "USD"
        payment.createdAt = Date(timeIntervalSince1970: 1_000)
        return id
    }
    
    private func goalWithMovesEditedLast(on server: MemorySyncServer) async throws -> UUID {
        let goalID = UUID()
        let link = SyncValue.string(goalID.uuidString.lowercased())
        let money = SyncValue.object(["amount": .string("50"), "currencyCode": .string("USD")])
        let moves = (0..<150).map { index in
            SyncChange(entity: "goalMove", id: UUID(), kind: .insert, stamp: stamp + 1 + Int64(index), fields: [
                "goalID": link,
                "kind": .string("deposit"),
                "day": .string("2026-12-02"),
                "money": money
            ], stamps: nil)
        }
        
        _ = try await server.inject([SyncChange(entity: "goal", id: goalID, kind: .insert, stamp: stamp, fields: ["name": .string("Trip")], stamps: nil)])
        _ = try await server.inject(moves)
        _ = try await server.inject([SyncChange(entity: "goal", id: goalID, kind: .patch, stamp: stamp + 1_000, fields: ["name": .string("Trip to Japan")], stamps: nil)])
        return goalID
    }
    
    @Test func pageIsAppliedInSlicesAndStopsWhenASheetOpens() async throws {
        let server = MemorySyncServer()
        let tablet = try Fixture.syncDevice(2)
        let payments = { (try? tablet.count(of: PaymentEntity.self)) ?? 0 }
        _ = try await server.inject((0..<250).map { index in
            SyncChange(entity: "payment", id: UUID(), kind: .insert, stamp: stamp + Int64(index), fields: [
                "name": .string("Service \(index)"),
                "kind": .string("subscription")
            ], stamps: nil)
        })
        
        _ = try await SyncPass(stack: tablet, transport: server, settings: nil, canApply: { payments() < 100 }) { true }.run()
        
        #expect(payments() == 100)
        #expect(try SyncOutbox(context: tablet.context).state().cursor == 0)
        
        try await sync(tablet, server)
        
        #expect(payments() == 250)
        #expect(tablet.pendingChanges() == 0)
    }
    
    @Test func parentEditedAfterItsChildrenParksNothingInOnePage() async throws {
        let server = MemorySyncServer()
        let goalID = try await goalWithMovesEditedLast(on: server)
        let fresh = try Fixture.syncDevice(3)
        var mostParked = 0
        
        _ = try await SyncPass(stack: fresh, transport: server, settings: nil, didReceive: { _ in
            mostParked = max(mostParked, (try? fresh.parkedCount()) ?? 0)
        }) { true }.run()
        
        let moves = try fresh.fetch(GoalMoveEntity.self, sortedBy: [])
        #expect(mostParked == 0)
        #expect(moves.count == 150)
        #expect(moves.allSatisfy { $0.goal?.id == goalID })
        #expect(try fresh.first(GoalEntity.self, id: goalID)?.name == "Trip to Japan")
        #expect(try fresh.parkedCount() == 0)
    }
    
    @Test func parkedRowsAreRetriedInSlices() async throws {
        let server = MemorySyncServer()
        let goalID = try await goalWithMovesEditedLast(on: server)
        let fresh = try Fixture.syncDevice(3)
        var received = 0
        
        _ = try await SyncPass(
            stack: fresh,
            transport: PagedTransport(server: server),
            settings: nil,
            canApply: { received < 151 || ((try? fresh.parkedCount()) ?? 0) > 50 },
            didReceive: { received += $0 }
        ) { true }.run()
        
        #expect(received == 151)
        #expect(try fresh.count(of: GoalMoveEntity.self) == 100)
        #expect(try fresh.parkedCount() == 50)
        
        try await sync(fresh, server)
        
        #expect(try fresh.count(of: GoalMoveEntity.self) == 150)
        #expect(try fresh.fetch(GoalMoveEntity.self, sortedBy: []).allSatisfy { $0.goal?.id == goalID })
        #expect(try fresh.parkedCount() == 0)
    }
    
    @Test func settingsThatChangeNothingDoNotRedraw() async throws {
        let server = MemorySyncServer()
        let phone = try Fixture.syncDevice(1)
        let settings = FakeSettings()
        try await sync(phone, server, settings: settings)
        settings.theme = "dark"
        try phone.recordSettingsChange([SyncSettingsField.dataPrefix + "theme"])
        var redraws = 0
        
        _ = try await SyncPass(stack: phone, transport: server, settings: settings, didApply: { redraws += 1 }) { true }.run()
        
        #expect(await server.settings.data["theme"] == .string("dark"))
        #expect(settings.theme == "dark")
        #expect(redraws == 0)
        #expect(phone.pendingChanges() == 0)
    }
    
    @Test func childDeletesQueueNothing() async throws {
        let server = MemorySyncServer()
        let phone = try Fixture.syncDevice(1)
        let tablet = try Fixture.syncDevice(2)
        let goal = GoalEntity(context: phone.context)
        goal.id = UUID()
        goal.name = "Trip"
        goal.target = 1000
        goal.currencyCode = "USD"
        goal.createdAt = Date(timeIntervalSince1970: 1_000)
        
        for _ in 0..<150 {
            let move = GoalMoveEntity(context: phone.context)
            move.id = UUID()
            move.kind = "deposit"
            move.amount = 50
            move.currencyCode = "USD"
            move.day = "2026-12-01"
            move.createdAt = Date(timeIntervalSince1970: 1_000)
            move.goal = goal
        }
        
        try phone.save()
        try await sync(phone, server)
        try await sync(tablet, server)
        #expect(try tablet.count(of: GoalMoveEntity.self) == 150)
        
        phone.context.delete(goal)
        try phone.save()
        try await sync(phone, server)
        let changed = try await SyncPass(stack: tablet, transport: server, settings: nil) { true }.pull()
        
        #expect(changed)
        #expect(try tablet.count(of: GoalEntity.self) == 0)
        #expect(try tablet.count(of: GoalMoveEntity.self) == 0)
        #expect(tablet.pendingChanges() == 0)
        #expect(try tablet.parkedCount() == 0)
    }
    
    @Test func pushRaisesTheClockToTheAnswersMaximum() async throws {
        let server = MemorySyncServer()
        let phone = try Fixture.syncDevice(1)
        let first = payment(in: phone, name: "Netflix")
        let second = payment(in: phone, name: "Spotify")
        try phone.save()
        try await sync(phone, server)
        let high = try SyncOutbox(context: phone.context).state().clock + (1_000_000 << 16)
        _ = try await server.inject([
            SyncChange(entity: "payment", id: first, kind: .patch, stamp: high, fields: ["purpose": .string("Family")], stamps: nil),
            SyncChange(entity: "payment", id: second, kind: .patch, stamp: high + (5 << 16), fields: ["purpose": .string("Work")], stamps: nil)
        ])
        
        for id in [first, second] {
            try #require(try phone.first(PaymentEntity.self, id: id)).purpose = "Mine"
        }
        try phone.save()
        
        _ = try await SyncPass(stack: phone, transport: server, settings: nil, pushOnly: true) { true }.run()
        
        #expect(try SyncOutbox(context: phone.context).state().clock == high + (5 << 16))
        #expect(try phone.first(PaymentEntity.self, id: first)?.purpose == "Family")
        #expect(try phone.first(PaymentEntity.self, id: second)?.purpose == "Work")
        #expect(phone.pendingChanges() == 0)
    }
}
