//
//  SyncManagerTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
final class SyncFlags {
    var isOnline = true
    var isEditing = false
    var resets: [Bool] = []
    var isAwakeInBackground = false
    var backgroundRequests = 0
}

actor ScriptedTransport: SyncTransport {
    enum WipeAnswer {
        case delivered
        case lost
        case lostThenOffline
        case refused
    }
    
    let server: MemorySyncServer
    private(set) var isWipeWaiting = false
    private var isOffline = false
    private var answer = WipeAnswer.delivered
    private var holdsWipe = false
    private var gate: CheckedContinuation<Void, Never>?
    
    init(server: MemorySyncServer) {
        self.server = server
    }
    
    func setOffline(_ value: Bool) {
        isOffline = value
    }
    
    func setWipeAnswer(_ value: WipeAnswer) {
        answer = value
    }
    
    func holdNextWipe() {
        holdsWipe = true
    }
    
    func releaseWipe() {
        isWipeWaiting = false
        gate?.resume()
        gate = nil
    }
    
    func pull(after cursor: Int64, epoch: Int64?, settingsAt: String?, limit: Int) async throws -> SyncPage {
        guard !isOffline else { throw URLError(.notConnectedToInternet) }
        return try await server.pull(after: cursor, epoch: epoch, settingsAt: settingsAt, limit: limit)
    }
    
    func push(_ changes: [SyncChange], settings: [String: SyncValue]?, epoch: Int64, settingsAt: String?) async throws -> SyncPushResponse {
        guard !isOffline else { throw URLError(.notConnectedToInternet) }
        return try await server.push(changes, settings: settings, epoch: epoch, settingsAt: settingsAt)
    }
    
    func wipe() async throws -> Int64 {
        guard !isOffline else { throw URLError(.notConnectedToInternet) }
        
        if holdsWipe {
            holdsWipe = false
            isWipeWaiting = true
            await withCheckedContinuation { gate = $0 }
        }
        
        switch answer {
        case .delivered:
            return try await server.wipe()
        case .lost:
            _ = try await server.wipe()
            throw URLError(.timedOut)
        case .lostThenOffline:
            _ = try await server.wipe()
            isOffline = true
            throw URLError(.networkConnectionLost)
        case .refused:
            throw URLError(.badServerResponse)
        }
    }
}

@MainActor
struct SyncManagerTests {
    private let wipeKey = AppStorageKey.wipeRequested.key
    
    private func suite(_ name: String = #function) throws -> UserDefaults {
        let suiteName = "ZazunaTests.SyncManager.\(name)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
    
    private func manager(_ stack: CoreDataStack, _ transport: any SyncTransport, flags: SyncFlags, defaults: UserDefaults) -> SyncManager {
        let manager = SyncManager(
            stack: stack,
            transport: transport,
            settings: nil,
            defaults: defaults,
            debounce: .seconds(60),
            isOnline: { flags.isOnline },
            isEditing: { flags.isEditing },
            beginBackground: {
                flags.isAwakeInBackground = true
                flags.backgroundRequests += 1
            },
            endBackground: { flags.isAwakeInBackground = false }
        )
        manager.onReset = { flags.resets.append($0) }
        return manager
    }
    
    private func idle(_ manager: SyncManager) async throws {
        for _ in 0..<500 {
            try await Task.sleep(for: .milliseconds(4))
            if manager.status != .saving { return }
        }
        Issue.record("Sync did not settle")
    }
    
    private func addPayment(to stack: CoreDataStack, name: String = "Netflix") throws {
        let payment = PaymentEntity(context: stack.context)
        payment.id = UUID()
        payment.name = name
        payment.amount = 9.99
        payment.currencyCode = "USD"
        payment.createdAt = Date(timeIntervalSince1970: 1_000)
        try stack.save()
    }
    
    private func started(_ manager: SyncManager, user: UUID = UUID()) async throws {
        manager.start(userID: user)
        try await idle(manager)
    }
    
    @Test func wipeErasesThisDeviceWithoutTheOtherDeviceNotice() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let defaults = try suite()
        let manager = manager(stack, server, flags: flags, defaults: defaults)
        try addPayment(to: stack)
        try await started(manager)
        #expect(await server.records.values.contains(where: { !$0.deleted }))
        
        try await manager.wipeData()
        try await idle(manager)
        
        #expect(try stack.count(of: PaymentEntity.self) == 0)
        #expect(await server.records.isEmpty)
        #expect(flags.resets == [true])
        #expect(!manager.isDataResetElsewhere)
        #expect(defaults.object(forKey: wipeKey) == nil)
        #expect(try SyncOutbox(context: stack.context).state().epoch == 1)
        manager.stop()
    }
    
    @Test func lostWipeAnswerIsConfirmedByTheProbe() async throws {
        let server = MemorySyncServer()
        let transport = ScriptedTransport(server: server)
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = manager(stack, transport, flags: flags, defaults: try suite())
        try addPayment(to: stack)
        try await started(manager)
        await transport.setWipeAnswer(.lost)
        
        try await manager.wipeData()
        try await idle(manager)
        
        #expect(try stack.count(of: PaymentEntity.self) == 0)
        #expect(flags.resets == [true])
        #expect(!manager.isDataResetElsewhere)
        manager.stop()
    }
    
    @Test func lostWipeAnswerWithoutAProbeIsSettledLaterWithoutTheNotice() async throws {
        let server = MemorySyncServer()
        let transport = ScriptedTransport(server: server)
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let defaults = try suite()
        let manager = manager(stack, transport, flags: flags, defaults: defaults)
        try addPayment(to: stack)
        try await started(manager)
        await transport.setWipeAnswer(.lostThenOffline)
        
        await #expect(throws: URLError.self) { try await manager.wipeData() }
        try await idle(manager)
        
        #expect(defaults.object(forKey: wipeKey) != nil)
        #expect(try stack.count(of: PaymentEntity.self) == 1)
        
        await transport.setOffline(false)
        manager.networkRestored()
        try await idle(manager)
        
        #expect(try stack.count(of: PaymentEntity.self) == 0)
        #expect(flags.resets == [true])
        #expect(!manager.isDataResetElsewhere)
        #expect(defaults.object(forKey: wipeKey) == nil)
        manager.stop()
    }
    
    @Test func refusedWipeKeepsTheDataAndALaterWipeElsewhereShowsTheNotice() async throws {
        let server = MemorySyncServer()
        let transport = ScriptedTransport(server: server)
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let defaults = try suite()
        let manager = manager(stack, transport, flags: flags, defaults: defaults)
        try addPayment(to: stack)
        try await started(manager)
        await transport.setWipeAnswer(.refused)
        
        await #expect(throws: URLError.self) { try await manager.wipeData() }
        try await idle(manager)
        
        #expect(defaults.object(forKey: wipeKey) == nil)
        #expect(try stack.count(of: PaymentEntity.self) == 1)
        #expect(flags.resets.isEmpty)
        
        _ = try await server.wipe()
        manager.request(force: true)
        try await idle(manager)
        
        #expect(try stack.count(of: PaymentEntity.self) == 0)
        #expect(flags.resets == [false])
        #expect(manager.isDataResetElsewhere)
        manager.stop()
    }
    
    @Test func wipeElsewhereWaitsForOpenSheetsAndBlocksPushes() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = manager(stack, server, flags: flags, defaults: try suite())
        try addPayment(to: stack)
        try await started(manager)
        
        flags.isEditing = true
        _ = try await server.wipe()
        try addPayment(to: stack, name: "Spotify")
        manager.request(force: true)
        try await idle(manager)
        
        #expect(try stack.count(of: PaymentEntity.self) == 2)
        #expect(await server.records.isEmpty)
        #expect(flags.resets.isEmpty)
        #expect(!manager.isDataResetElsewhere)
        
        let pushes = await server.pushes
        try addPayment(to: stack, name: "Music")
        manager.movedToBackground()
        await manager.flush()
        manager.request(force: true)
        try await idle(manager)
        #expect(await server.pushes == pushes)
        
        flags.isEditing = false
        manager.sheetsClosed()
        try await idle(manager)
        
        #expect(try stack.count(of: PaymentEntity.self) == 0)
        #expect(await server.records.isEmpty)
        #expect(flags.resets == [false])
        #expect(manager.isDataResetElsewhere)
        
        manager.dismissResetNotice()
        #expect(!manager.isDataResetElsewhere)
        manager.stop()
    }
    
    @Test func deferredResetRunsOnTheNextRequestWithoutASheetEvent() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = manager(stack, server, flags: flags, defaults: try suite())
        try addPayment(to: stack)
        try await started(manager)
        
        flags.isEditing = true
        _ = try await server.wipe()
        try addPayment(to: stack, name: "Spotify")
        manager.request(force: true)
        try await idle(manager)
        #expect(try stack.count(of: PaymentEntity.self) == 2)
        
        flags.isEditing = false
        manager.request(force: false)
        try await idle(manager)
        
        #expect(try stack.count(of: PaymentEntity.self) == 0)
        #expect(flags.resets == [false])
        manager.stop()
    }
    
    @Test func signOutDuringTheWipeDoesNotHoldTheNextSession() async throws {
        let server = MemorySyncServer()
        let transport = ScriptedTransport(server: server)
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = manager(stack, transport, flags: flags, defaults: try suite())
        try addPayment(to: stack)
        try await started(manager)
        await transport.holdNextWipe()
        
        let wipe = Task { try await manager.wipeData() }
        var waits = 0
        while !(await transport.isWipeWaiting), waits < 500 {
            waits += 1
            try await Task.sleep(for: .milliseconds(2))
        }
        
        let calls = await server.calls.count
        manager.stop()
        manager.start(userID: UUID())
        try await idle(manager)
        
        #expect(await server.calls.count > calls)
        
        await transport.releaseWipe()
        await #expect(throws: CancellationError.self) { try await wipe.value }
        manager.stop()
    }
    
    @Test func noPassRunsWhileTheWipeIsInFlight() async throws {
        let server = MemorySyncServer()
        let transport = ScriptedTransport(server: server)
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = manager(stack, transport, flags: flags, defaults: try suite())
        try addPayment(to: stack)
        try await started(manager)
        try addPayment(to: stack, name: "Spotify")
        await transport.holdNextWipe()
        
        let wipe = Task { try await manager.wipeData() }
        var waits = 0
        while !(await transport.isWipeWaiting), waits < 500 {
            waits += 1
            try await Task.sleep(for: .milliseconds(2))
        }
        #expect(await transport.isWipeWaiting)
        
        let calls = await server.calls.count
        manager.request(force: true)
        manager.movedToBackground()
        manager.networkRestored()
        manager.becameActive()
        await manager.flush()
        try await Task.sleep(for: .milliseconds(50))
        #expect(await server.calls.count == calls)
        
        await transport.releaseWipe()
        try await wipe.value
        try await idle(manager)
        
        #expect(try stack.count(of: PaymentEntity.self) == 0)
        #expect(flags.resets == [true])
        #expect(!manager.isDataResetElsewhere)
        manager.stop()
    }
    
    @Test func emptyAccountShowsTheRestoreScreenOnlyOnce() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = manager(stack, server, flags: flags, defaults: try suite())
        let user = UUID()
        
        manager.start(userID: user)
        #expect(manager.isRestoring)
        try await idle(manager)
        #expect(!manager.isRestoring)
        
        manager.stop()
        manager.start(userID: user)
        #expect(!manager.isRestoring)
        try await idle(manager)
        manager.stop()
    }
    
    @Test func relaunchAfterAWipeDoesNotShowTheRestoreScreen() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = manager(stack, server, flags: flags, defaults: try suite())
        let user = UUID()
        try addPayment(to: stack)
        try await started(manager, user: user)
        try await manager.wipeData()
        try await idle(manager)
        
        manager.stop()
        manager.start(userID: user)
        
        #expect(!manager.isRestoring)
        try await idle(manager)
        manager.stop()
    }
    
    @Test func updateRequiredPausesSyncAndAsksOnce() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = manager(stack, server, flags: flags, defaults: try suite())
        try addPayment(to: stack)
        await server.requireUpdate(true)
        try await started(manager)
        
        #expect(manager.isUpdateRequired)
        #expect(manager.isShowingUpdateNotice)
        #expect(manager.status == .updateRequired)
        manager.dismissUpdateNotice()
        
        let calls = await server.calls.count
        try addPayment(to: stack, name: "Spotify")
        manager.request(force: true)
        manager.networkRestored()
        manager.movedToBackground()
        await manager.flush()
        try await idle(manager)
        
        #expect(await server.calls.count == calls)
        #expect(try stack.count(of: PaymentEntity.self) == 2)
        
        manager.becameActive()
        try await idle(manager)
        
        #expect(manager.isUpdateRequired)
        #expect(!manager.isShowingUpdateNotice)
        
        await server.requireUpdate(false)
        manager.becameActive()
        try await idle(manager)
        
        #expect(!manager.isUpdateRequired)
        #expect(manager.status == .saved)
        #expect(await server.records.filter { $0.key.type == "payment" && !$0.value.deleted }.count == 2)
        manager.stop()
    }
    
    @Test func wipeIsRefusedWhileAnUpdateIsRequired() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let defaults = try suite()
        let manager = manager(stack, server, flags: flags, defaults: defaults)
        try addPayment(to: stack)
        try await started(manager)
        await server.requireUpdate(true)
        
        await #expect(throws: SyncUpdateRequired.self) { try await manager.wipeData() }
        
        #expect(manager.isUpdateRequired)
        #expect(!manager.isShowingUpdateNotice)
        #expect(defaults.object(forKey: wipeKey) == nil)
        #expect(try stack.count(of: PaymentEntity.self) == 1)
        #expect(await server.records.values.contains(where: { !$0.deleted }))
        
        await #expect(throws: SyncUpdateRequired.self) { try await manager.wipeData() }
        manager.stop()
    }
    
    @Test func pushOnLeavingTheAppKeepsItAwakeUntilTheChangesAreSent() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = manager(stack, server, flags: flags, defaults: try suite())
        try addPayment(to: stack)
        try await started(manager)
        try addPayment(to: stack, name: "Spotify")
        
        manager.movedToBackground()
        
        #expect(flags.isAwakeInBackground)
        #expect(flags.backgroundRequests == 1)
        
        try await idle(manager)
        
        #expect(!flags.isAwakeInBackground)
        #expect(await server.records.filter { $0.key.type == "payment" && !$0.value.deleted }.count == 2)
        manager.stop()
    }
    
    @Test func leavingWithNothingToSendAsksForNoTime() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = manager(stack, server, flags: flags, defaults: try suite())
        try addPayment(to: stack)
        try await started(manager)
        
        manager.movedToBackground()
        
        #expect(flags.backgroundRequests == 0)
        #expect(!flags.isAwakeInBackground)
        manager.stop()
    }
    
    @Test func returningToTheAppOrSigningOutGivesTheTimeBack() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = manager(stack, server, flags: flags, defaults: try suite())
        try addPayment(to: stack)
        try await started(manager)
        
        try addPayment(to: stack, name: "Spotify")
        manager.movedToBackground()
        manager.becameActive()
        
        #expect(!flags.isAwakeInBackground)
        
        try await idle(manager)
        try addPayment(to: stack, name: "Music")
        manager.movedToBackground()
        manager.stop()
        
        #expect(!flags.isAwakeInBackground)
    }
    
    @Test func wipeNeedsTheNetwork() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = manager(stack, server, flags: flags, defaults: try suite())
        try addPayment(to: stack)
        try await started(manager)
        flags.isOnline = false
        
        await #expect(throws: URLError.self) { try await manager.wipeData() }
        
        #expect(try stack.count(of: PaymentEntity.self) == 1)
        #expect(await server.records.values.contains(where: { !$0.deleted }))
        manager.stop()
    }
}
