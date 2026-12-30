//
//  SyncTimingTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct SyncTimingTests {
    private let server = MemorySyncServer()
    private let clock = TestClock()
    private let flags = SyncFlags()
    
    private func manager(_ stack: CoreDataStack, _ transport: (any SyncTransport)? = nil) -> SyncManager {
        SyncDevice.manager(stack, transport ?? server, flags: flags, defaults: TestPlace.defaults(), clock: clock)
    }
    
    private func started(_ manager: SyncManager) async {
        manager.start(userID: UUID())
        await SyncDevice.idle(manager)
    }
    
    private func payments(in stack: CoreDataStack) -> PaymentStore {
        PaymentStore(stack: stack, purchases: Fixture.purchases())
    }
    
    @Test func changesOfThreeSecondsAreSentTogether() async throws {
        let stack = try Fixture.syncDevice(1)
        let store = payments(in: stack)
        let manager = manager(stack)
        await started(manager)
        let pushes = await server.pushes
        
        try store.save(Fixture.payment(name: "Netflix"))
        try store.save(Fixture.payment(name: "Spotify"))
        await clock.waitForSleep(of: .seconds(3))
        
        #expect(manager.status == .waiting)
        #expect(manager.pendingCount == 2)
        
        clock.advance(by: .seconds(3))
        await until { manager.pendingCount == 0 }
        
        #expect(await server.pushes == pushes + 1)
        #expect(await server.records.count == 2)
        manager.stop()
    }
    
    @Test func everyMinuteBringsTheChangesOfAnotherDevice() async throws {
        let stack = try Fixture.syncDevice(1)
        let tablet = try Fixture.syncDevice(2)
        let store = payments(in: stack)
        let manager = manager(stack)
        await started(manager)
        try payments(in: tablet).save(Fixture.payment(name: "Netflix"))
        _ = try await SyncPass(stack: tablet, transport: server, settings: nil) { true }.run()
        await clock.waitForSleep(of: .seconds(60))
        
        #expect(store.payments.isEmpty)
        
        clock.advance(by: .seconds(60))
        await until { !store.payments.isEmpty }
        
        #expect(store.payments.map(\.name) == ["Netflix"])
        manager.stop()
    }
    
    @Test func returningWithinThirtySecondsDoesNotSyncAgain() async throws {
        let manager = manager(try Fixture.syncDevice(1))
        await started(manager)
        
        clock.advance(by: .seconds(29))
        manager.becameActive()
        
        #expect(manager.status == .saved)
        
        clock.advance(by: .seconds(1))
        manager.becameActive()
        
        #expect(manager.status == .saving)
        
        await SyncDevice.idle(manager)
        manager.stop()
    }
    
    @Test func everyRetryWaitsLonger() async throws {
        let transport = ScriptedTransport(server: server, pullFailures: .max)
        let manager = manager(try Fixture.syncDevice(1), transport)
        await started(manager)
        manager.movedToBackground()
        
        for (index, pause) in [3, 9, 27, 81, 243].enumerated() {
            await clock.waitForSleep(of: .seconds(pause))
            
            #expect(await transport.pulls == index + 1)
            
            clock.advance(by: .seconds(pause))
        }
        
        manager.stop()
    }
    
    @Test func restoreEndsWhenTheRetriesRunOut() async throws {
        let transport = ScriptedTransport(server: server, pullFailures: .max)
        let manager = manager(try Fixture.syncDevice(1), transport)
        await started(manager)
        
        for _ in 0..<4 {
            manager.request(force: true)
            await SyncDevice.idle(manager)
        }
        
        #expect(manager.isRestoring)
        #expect(flags.restores == 0)
        
        manager.request(force: true)
        await SyncDevice.idle(manager)
        
        #expect(!manager.isRestoring)
        #expect(flags.restores == 1)
        #expect(manager.status == .failed)
        manager.stop()
    }
}
