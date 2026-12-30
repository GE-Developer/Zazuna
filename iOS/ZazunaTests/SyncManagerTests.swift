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
@Suite(.timeLimit(.minutes(5)))
struct SyncManagerTests {
    private let wipeKey = AppStorageKey.wipeRequested.key
    private let restoreLimit = Duration.seconds(90)
    private let firstRetry = Duration.seconds(3)
    
    private func addPayment(to stack: CoreDataStack, name: String = "Netflix") throws {
        let payment = PaymentEntity(context: stack.context)
        payment.id = UUID()
        payment.name = name
        payment.amount = 9.99
        payment.currencyCode = "USD"
        payment.createdAt = Date(timeIntervalSince1970: 1_000)
        try stack.save()
    }
    
    private func started(_ manager: SyncManager, user: UUID = UUID()) async {
        manager.start(userID: user)
        await SyncDevice.idle(manager)
    }
    
    private func resetLikeAWipe(_ stack: CoreDataStack) throws {
        try stack.resetData(epoch: try SyncOutbox(context: stack.context).state().epoch)
    }
    
    @Test func wipeErasesThisDeviceWithoutTheOtherDeviceNotice() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let defaults = TestPlace.defaults()
        let manager = SyncDevice.manager(stack, server, flags: flags, defaults: defaults)
        try addPayment(to: stack)
        await started(manager)
        #expect(await server.records.values.contains(where: { !$0.deleted }))
        
        try await manager.wipeData()
        await SyncDevice.idle(manager)
        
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
        let manager = SyncDevice.manager(stack, transport, flags: flags, defaults: TestPlace.defaults())
        try addPayment(to: stack)
        await started(manager)
        await transport.setWipeAnswer(.lost)
        
        try await manager.wipeData()
        await SyncDevice.idle(manager)
        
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
        let defaults = TestPlace.defaults()
        let manager = SyncDevice.manager(stack, transport, flags: flags, defaults: defaults)
        try addPayment(to: stack)
        await started(manager)
        await transport.setWipeAnswer(.lostThenOffline)
        
        await #expect(throws: URLError.self) { try await manager.wipeData() }
        await SyncDevice.idle(manager)
        
        #expect(defaults.object(forKey: wipeKey) != nil)
        #expect(try stack.count(of: PaymentEntity.self) == 1)
        
        await transport.setOffline(false)
        manager.networkRestored()
        await SyncDevice.idle(manager)
        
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
        let defaults = TestPlace.defaults()
        let manager = SyncDevice.manager(stack, transport, flags: flags, defaults: defaults)
        try addPayment(to: stack)
        await started(manager)
        await transport.setWipeAnswer(.refused)
        
        await #expect(throws: URLError.self) { try await manager.wipeData() }
        await SyncDevice.idle(manager)
        
        #expect(defaults.object(forKey: wipeKey) == nil)
        #expect(try stack.count(of: PaymentEntity.self) == 1)
        #expect(flags.resets.isEmpty)
        
        _ = try await server.wipe()
        manager.request(force: true)
        await SyncDevice.idle(manager)
        
        #expect(try stack.count(of: PaymentEntity.self) == 0)
        #expect(flags.resets == [false])
        #expect(manager.isDataResetElsewhere)
        manager.stop()
    }
    
    @Test func wipeElsewhereWaitsForOpenSheetsAndBlocksPushes() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = SyncDevice.manager(stack, server, flags: flags, defaults: TestPlace.defaults())
        try addPayment(to: stack)
        await started(manager)
        
        flags.isEditing = true
        _ = try await server.wipe()
        try addPayment(to: stack, name: "Spotify")
        manager.request(force: true)
        await SyncDevice.idle(manager)
        
        #expect(try stack.count(of: PaymentEntity.self) == 2)
        #expect(await server.records.isEmpty)
        #expect(flags.resets.isEmpty)
        #expect(!manager.isDataResetElsewhere)
        
        let pushes = await server.pushes
        try addPayment(to: stack, name: "Music")
        manager.movedToBackground()
        await manager.flush()
        manager.request(force: true)
        await SyncDevice.idle(manager)
        #expect(await server.pushes == pushes)
        
        flags.isEditing = false
        manager.sheetsClosed()
        await SyncDevice.idle(manager)
        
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
        let manager = SyncDevice.manager(stack, server, flags: flags, defaults: TestPlace.defaults())
        try addPayment(to: stack)
        await started(manager)
        
        flags.isEditing = true
        _ = try await server.wipe()
        try addPayment(to: stack, name: "Spotify")
        manager.request(force: true)
        await SyncDevice.idle(manager)
        #expect(try stack.count(of: PaymentEntity.self) == 2)
        
        flags.isEditing = false
        manager.request(force: false)
        await SyncDevice.idle(manager)
        
        #expect(try stack.count(of: PaymentEntity.self) == 0)
        #expect(flags.resets == [false])
        manager.stop()
    }
    
    @Test func signOutDuringTheWipeDoesNotHoldTheNextSession() async throws {
        let server = MemorySyncServer()
        let gate = Gate()
        let transport = ScriptedTransport(server: server, wipeGate: gate)
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = SyncDevice.manager(stack, transport, flags: flags, defaults: TestPlace.defaults())
        try addPayment(to: stack)
        await started(manager)
        
        let wipe = Task { try await manager.wipeData() }
        await gate.waitUntilReached()
        
        let calls = await server.calls.count
        manager.stop()
        manager.start(userID: UUID())
        await SyncDevice.idle(manager)
        
        #expect(await server.calls.count > calls)
        
        gate.open()
        await #expect(throws: CancellationError.self) { try await wipe.value }
        manager.stop()
    }
    
    @Test func noPassRunsWhileTheWipeIsInFlight() async throws {
        let server = MemorySyncServer()
        let gate = Gate()
        let transport = ScriptedTransport(server: server, wipeGate: gate)
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = SyncDevice.manager(stack, transport, flags: flags, defaults: TestPlace.defaults())
        try addPayment(to: stack)
        await started(manager)
        try addPayment(to: stack, name: "Spotify")
        
        let wipe = Task { try await manager.wipeData() }
        await gate.waitUntilReached()
        
        let calls = await server.calls.count
        manager.request(force: true)
        manager.movedToBackground()
        manager.networkRestored()
        manager.becameActive()
        await manager.flush()
        
        #expect(manager.status == .waiting)
        #expect(await server.calls.count == calls)
        
        gate.open()
        try await wipe.value
        await SyncDevice.idle(manager)
        
        #expect(try stack.count(of: PaymentEntity.self) == 0)
        #expect(flags.resets == [true])
        #expect(!manager.isDataResetElsewhere)
        manager.stop()
    }
    
    @Test func emptyAccountShowsTheRestoreScreenOnlyOnce() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = SyncDevice.manager(stack, server, flags: flags, defaults: TestPlace.defaults())
        let user = UUID()
        
        manager.start(userID: user)
        #expect(manager.isRestoring)
        await SyncDevice.idle(manager)
        #expect(!manager.isRestoring)
        
        manager.stop()
        manager.start(userID: user)
        #expect(!manager.isRestoring)
        await SyncDevice.idle(manager)
        manager.stop()
    }
    
    @Test func restoreCountsEveryRecordReceived() async throws {
        let server = MemorySyncServer()
        let user = UUID()
        let first = try Fixture.syncDevice(1)
        let firstManager = SyncDevice.manager(first, server, flags: SyncFlags(), defaults: TestPlace.defaults())
        try addPayment(to: first, name: "Netflix")
        try addPayment(to: first, name: "Spotify")
        try addPayment(to: first, name: "iCloud")
        await started(firstManager, user: user)
        firstManager.stop()
        let records = await server.records.count
        
        let second = try Fixture.syncDevice(2)
        let secondManager = SyncDevice.manager(second, server, flags: SyncFlags(), defaults: TestPlace.defaults())
        secondManager.start(userID: user)
        #expect(secondManager.isRestoring)
        #expect(secondManager.restoredCount == 0)
        await SyncDevice.idle(secondManager)
        
        #expect(records >= 3)
        #expect(secondManager.restoredCount == records)
        #expect(!secondManager.isRestoring)
        secondManager.stop()
    }
    
    @Test func relaunchAfterAWipeDoesNotShowTheRestoreScreen() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = SyncDevice.manager(stack, server, flags: flags, defaults: TestPlace.defaults())
        let user = UUID()
        try addPayment(to: stack)
        await started(manager, user: user)
        try await manager.wipeData()
        await SyncDevice.idle(manager)
        
        manager.stop()
        manager.start(userID: user)
        
        #expect(!manager.isRestoring)
        await SyncDevice.idle(manager)
        manager.stop()
    }
    
    @Test func resetOnAnAccountWithoutRecordsDoesNotShowTheRestoreScreen() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = SyncDevice.manager(stack, server, flags: flags, defaults: TestPlace.defaults())
        let user = UUID()
        await started(manager, user: user)
        manager.stop()
        try resetLikeAWipe(stack)
        
        manager.start(userID: user)
        
        #expect(!manager.isRestoring)
        #expect(!manager.hasServerSettings)
        
        await SyncDevice.idle(manager)
        
        #expect(flags.restores == 1)
        #expect(manager.hasServerSettings)
        manager.stop()
    }
    
    @Test func resetWithAnOfflineFirstLaunchDoesNotShowTheRestoreScreenLater() async throws {
        let server = MemorySyncServer()
        let transport = ScriptedTransport(server: server)
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = SyncDevice.manager(stack, transport, flags: flags, defaults: TestPlace.defaults())
        let user = UUID()
        await started(manager, user: user)
        manager.stop()
        try resetLikeAWipe(stack)
        
        flags.isOnline = false
        await transport.setOffline(true)
        await started(manager, user: user)
        manager.stop()
        flags.isOnline = true
        await transport.setOffline(false)
        manager.start(userID: user)
        
        #expect(!manager.isRestoring)
        
        await SyncDevice.idle(manager)
        
        #expect(flags.restores == 1)
        #expect(manager.hasServerSettings)
        manager.stop()
    }
    
    @Test func updateRequiredPausesSyncAndAsksOnce() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = SyncDevice.manager(stack, server, flags: flags, defaults: TestPlace.defaults())
        try addPayment(to: stack)
        await server.requireUpdate(true)
        await started(manager)
        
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
        await SyncDevice.idle(manager)
        
        #expect(await server.calls.count == calls)
        #expect(try stack.count(of: PaymentEntity.self) == 2)
        
        manager.becameActive()
        await SyncDevice.idle(manager)
        
        #expect(manager.isUpdateRequired)
        #expect(!manager.isShowingUpdateNotice)
        
        await server.requireUpdate(false)
        manager.becameActive()
        await SyncDevice.idle(manager)
        
        #expect(!manager.isUpdateRequired)
        #expect(manager.status == .saved)
        #expect(await server.records.filter { $0.key.type == "payment" && !$0.value.deleted }.count == 2)
        manager.stop()
    }
    
    @Test func wipeIsRefusedWhileAnUpdateIsRequired() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let defaults = TestPlace.defaults()
        let manager = SyncDevice.manager(stack, server, flags: flags, defaults: defaults)
        try addPayment(to: stack)
        await started(manager)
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
        let manager = SyncDevice.manager(stack, server, flags: flags, defaults: TestPlace.defaults())
        try addPayment(to: stack)
        await started(manager)
        try addPayment(to: stack, name: "Spotify")
        
        manager.movedToBackground()
        
        #expect(flags.isAwakeInBackground)
        #expect(flags.backgroundRequests == 1)
        
        await SyncDevice.idle(manager)
        
        #expect(!flags.isAwakeInBackground)
        #expect(await server.records.filter { $0.key.type == "payment" && !$0.value.deleted }.count == 2)
        manager.stop()
    }
    
    @Test func leavingWithNothingToSendAsksForNoTime() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = SyncDevice.manager(stack, server, flags: flags, defaults: TestPlace.defaults())
        try addPayment(to: stack)
        await started(manager)
        
        manager.movedToBackground()
        
        #expect(flags.backgroundRequests == 0)
        #expect(!flags.isAwakeInBackground)
        manager.stop()
    }
    
    @Test func returningToTheAppOrSigningOutGivesTheTimeBack() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = SyncDevice.manager(stack, server, flags: flags, defaults: TestPlace.defaults())
        try addPayment(to: stack)
        await started(manager)
        
        try addPayment(to: stack, name: "Spotify")
        manager.movedToBackground()
        manager.becameActive()
        
        #expect(!flags.isAwakeInBackground)
        
        await SyncDevice.idle(manager)
        try addPayment(to: stack, name: "Music")
        manager.movedToBackground()
        manager.stop()
        
        #expect(!flags.isAwakeInBackground)
    }
    
    @Test func wipeNeedsTheNetwork() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = SyncDevice.manager(stack, server, flags: flags, defaults: TestPlace.defaults())
        try addPayment(to: stack)
        await started(manager)
        flags.isOnline = false
        
        await #expect(throws: URLError.self) { try await manager.wipeData() }
        
        #expect(try stack.count(of: PaymentEntity.self) == 1)
        #expect(await server.records.values.contains(where: { !$0.deleted }))
        manager.stop()
    }
    
    @Test func firstDownloadEndCallsTheRestoredHookOnce() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let manager = SyncDevice.manager(stack, server, flags: SyncFlags(), defaults: TestPlace.defaults())
        var seen: [Bool] = []
        manager.onRestored = { [weak manager] in
            guard let manager else { return }
            seen.append(!manager.isRestoring && manager.hasServerSettings)
        }
        
        manager.start(userID: UUID())
        
        #expect(manager.isRestoring)
        #expect(seen.isEmpty)
        
        await SyncDevice.idle(manager)
        
        #expect(!manager.isRestoring)
        #expect(seen == [true])
        
        manager.request(force: true)
        await SyncDevice.idle(manager)
        
        #expect(seen == [true])
        manager.stop()
    }
    
    @Test func restoreTimeoutCallsTheHookOnceAndTheLatePassDoesNot() async throws {
        let server = MemorySyncServer()
        let gate = Gate()
        let clock = TestClock()
        let transport = ScriptedTransport(server: server, pullGate: gate)
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = SyncDevice.manager(stack, transport, flags: flags, defaults: TestPlace.defaults(), clock: clock)
        
        manager.start(userID: UUID())
        await gate.waitUntilReached()
        await clock.waitForSleep(of: restoreLimit)
        
        #expect(manager.isRestoring)
        #expect(flags.restores == 0)
        
        clock.advance(by: restoreLimit)
        await until { !manager.isRestoring }
        
        #expect(flags.restores == 1)
        #expect(manager.status == .saving)
        
        gate.open()
        await SyncDevice.idle(manager)
        
        #expect(flags.restores == 1)
        #expect(manager.hasServerSettings)
        manager.stop()
    }
    
    @Test func relaunchWithoutARestoreNeverCallsTheHook() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = SyncDevice.manager(stack, server, flags: flags, defaults: TestPlace.defaults())
        let user = UUID()
        await started(manager, user: user)
        
        #expect(flags.restores == 1)
        
        manager.stop()
        manager.start(userID: user)
        
        #expect(!manager.isRestoring)
        
        await SyncDevice.idle(manager)
        
        #expect(flags.restores == 1)
        manager.stop()
    }
    
    @Test func stopNeverCallsTheHook() async throws {
        let server = MemorySyncServer()
        let gate = Gate()
        let clock = TestClock()
        let transport = ScriptedTransport(server: server, pullGate: gate)
        let flags = SyncFlags()
        let manager = SyncDevice.manager(try Fixture.syncDevice(1), transport, flags: flags, defaults: TestPlace.defaults(), clock: clock)
        
        manager.start(userID: UUID())
        await gate.waitUntilReached()
        await clock.waitForSleep(of: restoreLimit)
        
        #expect(manager.isRestoring)
        
        manager.stop()
        
        #expect(!manager.isRestoring)
        
        await clock.waitUntilNobodySleeps()
        gate.open()
        
        #expect(flags.restores == 0)
        
        await started(manager)
        
        #expect(flags.restores == 1)
        manager.stop()
    }
    
    @Test func hasServerSettingsTurnsTrueAfterTheFirstPull() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let manager = SyncDevice.manager(stack, server, flags: SyncFlags(), defaults: TestPlace.defaults())
        
        #expect(!manager.hasServerSettings)
        
        await started(manager)
        
        #expect(manager.hasServerSettings)
        manager.stop()
    }
    
    @Test func balanceQuestionIsAskedWhenTheSettingsComeBackAfterAReset() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let manager = SyncDevice.manager(stack, server, flags: SyncFlags(), defaults: TestPlace.defaults())
        let balance = BalanceSettings(defaults: TestPlace.defaults())
        let user = UUID()
        var arrivals = 0
        let ask = { [weak manager] in
            guard let manager else { return }
            balance.ask(isNewAccount: true, hasServerSettings: manager.hasServerSettings, hasRecords: stack.hasRecords(besides: [CategoryEntity.self]))
        }
        manager.onSettingsArrived = {
            arrivals += 1
            ask()
        }
        await started(manager, user: user)
        
        #expect(arrivals == 0)
        
        manager.stop()
        try resetLikeAWipe(stack)
        manager.start(userID: user)
        ask()
        
        #expect(!manager.hasServerSettings)
        #expect(!balance.isAsking)
        
        await SyncDevice.idle(manager)
        
        #expect(arrivals == 1)
        #expect(balance.isAsking)
        
        manager.request(force: true)
        await SyncDevice.idle(manager)
        
        #expect(arrivals == 1)
        manager.stop()
    }
    
    @Test func settingsArrivalWaitsUntilTheSheetsClose() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = SyncDevice.manager(stack, server, flags: flags, defaults: TestPlace.defaults())
        let user = UUID()
        var arrivals = 0
        manager.onSettingsArrived = { arrivals += 1 }
        await started(manager, user: user)
        manager.stop()
        try resetLikeAWipe(stack)
        _ = try await server.inject([SyncChange(entity: "payment", id: UUID(), kind: .insert, stamp: 5_000 << 10, fields: ["name": .string("Netflix"), "kind": .string("subscription")], stamps: nil)])
        stack.observeChanges { [weak manager] in
            if manager?.hasServerSettings == true {
                flags.isEditing = true
            }
        }
        
        manager.start(userID: user)
        await SyncDevice.idle(manager)
        
        #expect(flags.isEditing)
        #expect(arrivals == 0)
        
        flags.isEditing = false
        manager.sheetsClosed()
        
        #expect(arrivals == 1)
        
        await SyncDevice.idle(manager)
        
        #expect(arrivals == 1)
        manager.stop()
    }
    
    @Test func failedFirstPullKeepsTheRestoreUntilTheRetrySucceeds() async throws {
        let server = MemorySyncServer()
        let gate = Gate()
        let clock = TestClock()
        let transport = ScriptedTransport(server: server, pullFailures: 1, pullGate: gate)
        let stack = try Fixture.syncDevice(1)
        let manager = SyncDevice.manager(stack, transport, flags: SyncFlags(), defaults: TestPlace.defaults(), clock: clock)
        var seen: [Bool] = []
        manager.onRestored = { [weak manager] in
            guard let manager else { return }
            seen.append(!manager.isRestoring && manager.hasServerSettings)
        }
        
        await started(manager)
        
        #expect(manager.status == .failed)
        #expect(manager.isRestoring)
        #expect(await transport.pulls == 1)
        
        await clock.waitForSleep(of: firstRetry)
        clock.advance(by: firstRetry)
        await gate.waitUntilReached()
        
        #expect(await transport.pulls == 2)
        #expect(manager.isRestoring)
        #expect(seen.isEmpty)
        
        gate.open()
        await SyncDevice.idle(manager)
        
        #expect(!manager.isRestoring)
        #expect(seen == [true])
        
        manager.request(force: true)
        await SyncDevice.idle(manager)
        
        #expect(seen == [true])
        manager.stop()
    }
    
    @Test func failedFirstPullWhileOfflineKeepsTheRestoreUntilTheNetworkReturns() async throws {
        let server = MemorySyncServer()
        let transport = ScriptedTransport(server: server)
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = SyncDevice.manager(stack, transport, flags: flags, defaults: TestPlace.defaults())
        var seen: [Bool] = []
        manager.onRestored = { [weak manager] in
            guard let manager else { return }
            seen.append(!manager.isRestoring && manager.hasServerSettings)
        }
        await transport.setOffline(true)
        
        manager.start(userID: UUID())
        flags.isOnline = false
        
        #expect(manager.isRestoring)
        
        await SyncDevice.idle(manager)
        
        #expect(manager.isRestoring)
        #expect(seen.isEmpty)
        #expect(!manager.hasServerSettings)
        
        await transport.setOffline(false)
        flags.isOnline = true
        manager.networkRestored()
        await SyncDevice.idle(manager)
        
        #expect(!manager.isRestoring)
        #expect(seen == [true])
        
        manager.request(force: true)
        await SyncDevice.idle(manager)
        
        #expect(seen == [true])
        manager.stop()
    }
    
    @Test func failingPassesKeepTheRestoreUntilTheLimitAndCallTheHookOnce() async throws {
        let server = MemorySyncServer()
        let clock = TestClock()
        let transport = ScriptedTransport(server: server, pullFailures: .max)
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = SyncDevice.manager(stack, transport, flags: flags, defaults: TestPlace.defaults(), clock: clock)
        
        await started(manager)
        manager.request(force: true)
        await SyncDevice.idle(manager)
        manager.networkRestored()
        await SyncDevice.idle(manager)
        
        #expect(manager.isRestoring)
        #expect(flags.restores == 0)
        #expect(await transport.pulls == 3)
        
        await clock.waitForSleep(of: restoreLimit)
        clock.advance(by: restoreLimit)
        await until { !manager.isRestoring }
        await SyncDevice.idle(manager)
        
        #expect(flags.restores == 1)
        #expect(!manager.hasServerSettings)
        
        let pulls = await transport.pulls
        manager.request(force: true)
        await SyncDevice.idle(manager)
        
        #expect(await transport.pulls > pulls)
        #expect(flags.restores == 1)
        manager.stop()
    }
    
    @Test func stopDuringTheExtendedRestoreNeverCallsTheHook() async throws {
        let server = MemorySyncServer()
        let clock = TestClock()
        let transport = ScriptedTransport(server: server, pullFailures: 1)
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let manager = SyncDevice.manager(stack, transport, flags: flags, defaults: TestPlace.defaults(), clock: clock)
        
        await started(manager)
        await clock.waitForSleep(of: firstRetry)
        await clock.waitForSleep(of: restoreLimit)
        
        #expect(manager.isRestoring)
        #expect(flags.restores == 0)
        
        manager.stop()
        
        #expect(!manager.isRestoring)
        
        await clock.waitUntilNobodySleeps()
        clock.advance(by: restoreLimit)
        
        #expect(await transport.pulls == 1)
        #expect(flags.restores == 0)
    }
    
    @Test func restoreEndsWithTheRecordsBeforeTheChatsStart() async throws {
        let server = MemorySyncServer()
        let phone = try Fixture.syncDevice(1)
        let tablet = try Fixture.syncDevice(2)
        let flags = SyncFlags()
        try addPayment(to: phone)
        _ = try seededChat(in: AssistantStore(stack: phone), messages: 3)
        _ = try await SyncPass(stack: phone, transport: server, settings: nil) { true }.run()
        let transport = ChatsHookTransport(server: server) { flags.restoresAtChatsPull.append(flags.restores) }
        let manager = SyncDevice.manager(tablet, transport, flags: flags, defaults: TestPlace.defaults())
        manager.onChatsApplied = { flags.chatPages += 1 }
        
        manager.start(userID: UUID())
        
        #expect(manager.isRestoring)
        
        await SyncDevice.idle(manager)
        
        #expect(flags.restoresAtChatsPull == [1])
        #expect(flags.restores == 1)
        #expect(flags.chatPages == 1)
        #expect(manager.restoredCount == 1)
        #expect(try tablet.count(of: AssistantMessageEntity.self) == 3)
        manager.stop()
    }
    
    @Test func accountWithOnlyChatsStillLooksEmpty() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let flags = SyncFlags()
        let balance = BalanceSettings(defaults: TestPlace.defaults())
        _ = try seededChat(in: AssistantStore(stack: stack), messages: 2)
        let manager = SyncDevice.manager(stack, server, flags: flags, defaults: TestPlace.defaults())
        
        #expect(!stack.hasRecords(besides: [CategoryEntity.self]))
        
        manager.start(userID: UUID())
        
        #expect(manager.isRestoring)
        
        await SyncDevice.idle(manager)
        balance.ask(isNewAccount: true, hasServerSettings: manager.hasServerSettings, hasRecords: stack.hasRecords(besides: [CategoryEntity.self]))
        
        #expect(flags.restores == 1)
        #expect(balance.isAsking)
        #expect(await server.records.count == 3)
        manager.stop()
    }
    
    @Test func failedChatsPullLeavesTheRecordsStatusAlone() async throws {
        let server = MemorySyncServer()
        let stack = try Fixture.syncDevice(1)
        let manager = SyncDevice.manager(stack, server, flags: SyncFlags(), defaults: TestPlace.defaults())
        await server.failChatPulls(true)
        try addPayment(to: stack)
        
        await started(manager)
        
        #expect(manager.status == .saved)
        #expect(!manager.hasFailures)
        #expect(await server.streams.contains(.chats))
        #expect(await server.records.values.contains(where: { !$0.deleted }))
        #expect(!stack.context.hasChanges)
        manager.stop()
    }
}
