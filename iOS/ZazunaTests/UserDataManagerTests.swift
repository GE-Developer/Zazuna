//
//  UserDataManagerTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct UserDataManagerTests {
    private let anna = UUID()
    private let boris = UUID()
    private let day: TimeInterval = 24 * 60 * 60
    
    // MARK: - Accounts
    
    @Test func anotherAccountStartsWithAnEmptyPhone() throws {
        let phone = try Phone()
        let categories = try phone.usage.stack.count(of: CategoryEntity.self)
        phone.signIn(anna)
        try phone.fill()
        
        phone.signIn(boris)
        
        #expect(phone.log.calls == [
            .clearAssistant,
            .signedIn(anna, hasRecords: false),
            .signedOut(hasRecords: true),
            .clearDevice,
            .clearAssistant,
            .clearAssistant,
            .signedIn(boris, hasRecords: false)
        ])
        #expect(!phone.hasRecords)
        #expect(!phone.hasIcons)
        #expect(categories > 0)
        #expect(try phone.usage.stack.count(of: CategoryEntity.self) == categories)
        #expect(phone.manager.userID == boris)
        #expect(phone.owner == boris.uuidString.lowercased())
        #expect(!phone.manager.hasKeptData)
        phone.sync.stop()
    }
    
    @Test func theSameAccountTwiceChangesNothing() throws {
        let phone = try Phone()
        phone.signIn(anna)
        try phone.fill()
        
        phone.signIn(anna)
        
        #expect(phone.log.calls == [.clearAssistant, .signedIn(anna, hasRecords: false)])
        #expect(phone.hasRecords)
        phone.sync.stop()
    }
    
    @Test func signingOutErasesTheDataAndTheAccountSettings() throws {
        let phone = try Phone()
        let defaults = phone.usage.defaults
        let currency = phone.usage.currency
        let accountKeys = AppStorageKey.allCases.filter { $0.isUserScoped }
        let regionCode = CurrencyManager(defaults: TestPlace.defaults(), cacheURL: phone.icons).baseCode
        let otherCode = regionCode == "EUR" ? "USD" : "EUR"
        phone.signIn(anna)
        try phone.fill()
        accountKeys.forEach { defaults.set("text", forKey: $0.key) }
        defaults.set("dark", forKey: AppStorageKey.theme.key)
        currency.choose(base: otherCode)
        currency.choose(entry: otherCode)
        phone.usage.balanceSettings.choose(true)
        
        phone.signOut()
        
        #expect(phone.manager.userID == nil)
        #expect(!phone.hasRecords)
        #expect(!phone.manager.hasPending)
        #expect(!phone.hasIcons)
        #expect(accountKeys.allSatisfy { defaults.object(forKey: $0.key) == nil })
        #expect(phone.owner == nil)
        #expect(!phone.manager.hasKeptData)
        #expect(defaults.string(forKey: AppStorageKey.theme.key) == "dark")
        #expect(currency.baseCode == regionCode)
        #expect(currency.entryChoice == nil)
        #expect(phone.usage.balanceSettings.choice == .unanswered)
    }
    
    // MARK: - Kept data
    
    @Test func aForcedSignOutKeepsEverythingForTheSameAccount() throws {
        let phone = try Phone()
        let nameKey = AppStorageKey.profileName.key
        phone.signIn(anna)
        let asset = try phone.fill()
        phone.usage.defaults.set("Anna", forKey: nameKey)
        
        phone.signOut(keepsFiles: true)
        
        #expect(phone.manager.userID == nil)
        #expect(phone.manager.hasKeptData)
        #expect(phone.keptSince == Usage.now)
        #expect(phone.owner == anna.uuidString.lowercased())
        #expect(phone.hasRecords)
        
        phone.signIn(anna)
        
        #expect(phone.usage.assets.asset(id: asset.id)?.amount == Decimal(1_000_000))
        #expect(phone.usage.defaults.string(forKey: nameKey) == "Anna")
        #expect(phone.hasIcons)
        #expect(!phone.manager.hasKeptData)
        #expect(phone.log.calls == [
            .clearAssistant,
            .signedIn(anna, hasRecords: false),
            .signedOut(hasRecords: true),
            .clearDevice,
            .clearAssistant,
            .signedIn(anna, hasRecords: true)
        ])
        phone.sync.stop()
    }
    
    @Test func keptDataIsErasedAfterThirtyDays() throws {
        let phone = try Phone()
        phone.signIn(anna)
        try phone.fill()
        phone.signOut(keepsFiles: true)
        
        phone.signOut(keepsFiles: true, at: Usage.now.addingTimeInterval(30 * day))
        
        #expect(phone.hasRecords)
        #expect(phone.manager.hasKeptData)
        
        phone.signOut(keepsFiles: true, at: Usage.now.addingTimeInterval(30 * day + 1))
        
        #expect(!phone.hasRecords)
        #expect(!phone.manager.hasKeptData)
        #expect(phone.owner == nil)
    }
    
    @Test func theThirtyDaysCountFromTheFirstForcedSignOut() throws {
        let phone = try Phone()
        phone.signIn(anna)
        try phone.fill()
        phone.signOut(keepsFiles: true)
        
        phone.signOut(keepsFiles: true, at: Usage.now.addingTimeInterval(10 * day))
        
        #expect(phone.keptSince == Usage.now)
        
        phone.signIn(anna, at: Usage.now.addingTimeInterval(20 * day))
        phone.signOut(keepsFiles: true, at: Usage.now.addingTimeInterval(40 * day))
        
        #expect(phone.keptSince == Usage.now.addingTimeInterval(40 * day))
        #expect(phone.hasRecords)
    }
    
    @Test func aPhoneWithoutAnOwnerKeepsNoMark() throws {
        let phone = try Phone()
        
        phone.signOut(keepsFiles: true)
        
        #expect(!phone.manager.hasKeptData)
        #expect(phone.log.calls == [.signedOut(hasRecords: false), .clearDevice, .clearAssistant])
    }
    
    @Test func keptDataIsErasedBeforeTheSyncOfTheNextOwnerStarts() async throws {
        let phone = try Phone()
        phone.signIn(anna)
        try phone.fill()
        phone.signOut(keepsFiles: true)
        phone.flags.isOnline = true
        
        phone.signIn(boris)
        
        #expect(phone.sync.isRestoring)
        #expect(phone.log.calls.last == .signedIn(boris, hasRecords: false))
        #expect(!phone.hasRecords)
        #expect(phone.owner == boris.uuidString.lowercased())
        #expect(!phone.manager.hasKeptData)
        
        await SyncDevice.idle(phone.sync)
        
        #expect(await phone.server.calls.contains("pull"))
        #expect(await phone.server.records.isEmpty)
        phone.sync.stop()
    }
    
    @Test func filesThatCannotBeErasedNeverOpenForTheNextOwner() throws {
        let phone = try Phone()
        phone.signIn(anna)
        try phone.fill()
        _ = try seededChat(in: phone.usage.chats, messages: 2)
        phone.signOut(keepsFiles: true)
        
        try phone.lockStore(true)
        phone.signIn(boris)
        
        #expect(phone.usage.stack.failure == .load)
        #expect(!phone.hasRecords)
        #expect(!phone.usage.chats.hasChats())
        #expect(phone.owner == nil)
        
        phone.usage.stack.load()
        #expect(!phone.usage.stack.isReady)
        
        try phone.lockStore(false)
        phone.usage.stack.load()
        
        #expect(phone.usage.stack.isReady)
        #expect(!phone.hasRecords)
        #expect(!phone.usage.chats.hasChats())
        #expect(phone.owner == boris.uuidString.lowercased())
        phone.sync.stop()
    }
    
    @Test func keptChangesAreUnsentRecordsOfASignedOutUser() async throws {
        let phone = try Phone(isOnline: true)
        phone.signIn(anna)
        await SyncDevice.idle(phone.sync)
        
        #expect(!phone.manager.hasPending)
        
        try phone.fill()
        
        #expect(phone.manager.hasPending)
        #expect(!phone.manager.hasKeptChanges)
        
        phone.signOut(keepsFiles: true)
        
        #expect(phone.manager.hasKeptChanges)
        
        phone.signIn(anna)
        await SyncDevice.idle(phone.sync)
        phone.signOut(keepsFiles: true)
        
        #expect(await phone.server.records.count == 1)
        #expect(phone.manager.hasKeptData)
        #expect(!phone.manager.hasKeptChanges)
    }
    
    // MARK: - Import history
    
    @Test func aForcedSignOutGivesTheImportHistoryBackToTheSameAccount() async throws {
        let phone = try Phone()
        phone.signIn(anna)
        let id = await phone.addImport()
        
        phone.signOut(keepsFiles: true)
        
        #expect(phone.history.records.isEmpty)
        #expect(try await phone.storedImports() == [id])
        
        phone.signIn(anna)
        await until { !phone.history.records.isEmpty }
        
        #expect(phone.history.records.map(\.id) == [id])
        phone.sync.stop()
    }
    
    @Test func anotherAccountNeverGetsTheKeptImportHistory() async throws {
        let phone = try Phone()
        phone.signIn(anna)
        await phone.addImport()
        phone.signOut(keepsFiles: true)
        
        phone.signIn(boris)
        
        #expect(try await phone.storedImports().isEmpty)
        
        let id = await phone.addImport()
        
        #expect(phone.history.records.map(\.id) == [id])
        phone.sync.stop()
    }
    
    @Test func aPlainSignOutErasesTheImportHistory() async throws {
        let phone = try Phone()
        phone.signIn(anna)
        await phone.addImport()
        
        phone.signOut()
        
        #expect(phone.history.records.isEmpty)
        #expect(try await phone.storedImports().isEmpty)
    }
    
    @Test func theImportHistoryIsErasedTogetherWithExpiredData() async throws {
        let phone = try Phone()
        phone.signIn(anna)
        let id = await phone.addImport()
        phone.signOut(keepsFiles: true)
        phone.signOut(keepsFiles: true, at: Usage.now.addingTimeInterval(30 * day))
        
        #expect(try await phone.storedImports() == [id])
        
        phone.signOut(keepsFiles: true, at: Usage.now.addingTimeInterval(30 * day + 1))
        
        #expect(try await phone.storedImports().isEmpty)
    }
    
    @Test func wipingTheAccountErasesTheImportHistory() async throws {
        let phone = try Phone(isOnline: true)
        phone.signIn(anna)
        await SyncDevice.idle(phone.sync)
        await phone.addImport()
        
        try await phone.manager.wipeAllData()
        
        #expect(phone.history.records.isEmpty)
        #expect(try await phone.storedImports().isEmpty)
        phone.sync.stop()
    }
    
    // MARK: - Wipe
    
    @Test func aWipeOnAnotherDeviceClearsThisPhoneAndKeepsTheUser() async throws {
        let phone = try Phone(isOnline: true)
        let router = phone.usage.router
        phone.signIn(anna)
        await SyncDevice.idle(phone.sync)
        try phone.fill()
        router.startSession()
        router.selectedTab = .assets
        await phone.usage.balanceService.refresh(today: Usage.today)
        
        #expect(phone.usage.balanceService.current != nil)
        
        _ = try await phone.server.wipe()
        phone.sync.request(force: true)
        await SyncDevice.idle(phone.sync)
        
        #expect(phone.manager.resetCount == 1)
        #expect(phone.sync.isDataResetElsewhere)
        #expect(phone.log.calls == [.clearAssistant, .signedIn(anna, hasRecords: false), .clearDevice, .clearAssistant])
        #expect(!phone.hasRecords)
        #expect(!phone.hasIcons)
        #expect(!router.isSessionActive)
        #expect(router.selectedTab == .trends)
        #expect(phone.usage.balanceService.current == nil)
        #expect(phone.manager.userID == anna)
        #expect(phone.owner == anna.uuidString.lowercased())
        phone.sync.stop()
    }
    
    @Test func wipingTheAccountHereShowsNoNotice() async throws {
        let phone = try Phone(isOnline: true)
        phone.signIn(anna)
        await SyncDevice.idle(phone.sync)
        try phone.fill()
        
        try await phone.manager.wipeAllData()
        
        #expect(phone.manager.resetCount == 1)
        #expect(!phone.sync.isDataResetElsewhere)
        #expect(!phone.hasRecords)
        #expect(phone.manager.userID == anna)
        phone.sync.stop()
    }
    
    @Test func linksWaitForTheWipeAndOpenWhenItFails() async throws {
        let gate = Gate()
        let phone = try Phone(isOnline: true, wipeGate: gate)
        let router = phone.usage.router
        let manager = phone.manager
        phone.signIn(anna)
        await SyncDevice.idle(phone.sync)
        try phone.fill()
        router.startSession()
        await phone.transport.setWipeAnswer(.refused)
        
        let wipe = Task { try await manager.wipeAllData() }
        await gate.waitUntilReached()
        router.open(.payments)
        
        #expect(router.selectedTab == .trends)
        
        gate.open()
        await #expect(throws: URLError.self) { try await wipe.value }
        
        #expect(router.selectedTab == .home)
        #expect(phone.hasRecords)
        #expect(phone.manager.resetCount == 0)
        phone.sync.stop()
    }
    
    // MARK: - Balance question
    
    @Test func onlyAnAccountYoungerThanAWeekIsAskedAboutTheBalance() async throws {
        let phone = try Phone(isOnline: true)
        let balance = phone.usage.balanceSettings
        phone.signIn(anna, createdAt: Usage.now.addingTimeInterval(-6 * day))
        
        #expect(phone.sync.isRestoring)
        #expect(!balance.isAsking)
        
        await SyncDevice.idle(phone.sync)
        
        #expect(balance.isAsking)
        
        phone.signOut(keepsFiles: true)
        
        #expect(!balance.isAsking)
        
        phone.signIn(anna, createdAt: Usage.now.addingTimeInterval(-6 * day))
        
        #expect(!phone.sync.isRestoring)
        #expect(balance.isAsking)
        
        phone.signOut(keepsFiles: true)
        phone.signIn(anna, createdAt: Usage.now.addingTimeInterval(-7 * day))
        
        #expect(!balance.isAsking)
        
        phone.signOut(keepsFiles: true)
        try phone.fill()
        phone.signIn(anna, createdAt: Usage.now.addingTimeInterval(-6 * day))
        
        #expect(!balance.isAsking)
        phone.sync.stop()
    }
    
    @Test func theBalanceQuestionReturnsAfterAWipeOnAnotherDevice() async throws {
        let phone = try Phone(isOnline: true)
        let balance = phone.usage.balanceSettings
        phone.signIn(anna, createdAt: Usage.now.addingTimeInterval(-6 * day))
        await SyncDevice.idle(phone.sync)
        try phone.fill()
        phone.signOut(keepsFiles: true)
        phone.signIn(anna, createdAt: Usage.now.addingTimeInterval(-6 * day))
        await SyncDevice.idle(phone.sync)
        
        #expect(!balance.isAsking)
        
        _ = try await phone.server.wipe()
        phone.sync.request(force: true)
        await SyncDevice.idle(phone.sync)
        
        #expect(phone.manager.resetCount == 1)
        #expect(balance.isAsking)
        phone.sync.stop()
    }
    
    // MARK: - Sync
    
    @Test func changedSettingsGoToSyncOnlyWhileSomeoneIsSignedIn() throws {
        let phone = try Phone()
        phone.usage.currency.choose(base: "EUR")
        phone.usage.balanceSettings.choose(true)
        
        #expect(try phone.settingsFields().isEmpty)
        
        phone.signIn(anna)
        phone.usage.currency.choose(base: "JPY")
        
        #expect(try phone.settingsFields() == [SyncSettingsField.baseCurrency])
        
        phone.usage.balanceSettings.choose(true)
        
        #expect(try phone.settingsFields() == [SyncSettingsField.baseCurrency, SyncSettingsField.balance])
        phone.sync.stop()
    }
    
    @Test func flushTellsWhetherEverythingWasSent() async throws {
        let phone = try Phone(isOnline: true)
        phone.signIn(anna)
        await SyncDevice.idle(phone.sync)
        try phone.fill()
        await phone.transport.setOffline(true)
        
        #expect(await !phone.manager.flush())
        
        await phone.transport.setOffline(false)
        
        #expect(await phone.manager.flush())
        #expect(await phone.server.records.count == 1)
        phone.sync.stop()
    }
    
    @Test func returningToTheAppRefreshesTheGrantOnlyForASignedInUser() async throws {
        let phone = try Phone()
        
        phone.manager.appBecameActive()
        await until { !phone.log.calls.isEmpty }
        
        #expect(phone.log.calls == [.refreshLinks])
        
        phone.signIn(anna)
        phone.manager.appBecameActive()
        await until { phone.log.calls.last == .refreshGrants }
        
        #expect(phone.log.calls == [.refreshLinks, .clearAssistant, .signedIn(anna, hasRecords: false), .refreshLinks, .refreshGrants])
        phone.sync.stop()
    }
}

@MainActor
private struct Phone {
    let usage: Usage
    let server = MemorySyncServer()
    let flags = SyncFlags()
    let log = HookLog()
    let icons: URL
    let imports: URL
    let history: ImportHistoryStore
    let transport: ScriptedTransport
    let sync: SyncManager
    let manager: UserDataManager
    
    var hasRecords: Bool {
        usage.stack.hasRecords(besides: [CategoryEntity.self])
    }
    
    var hasIcons: Bool {
        FileManager.default.fileExists(atPath: icons.path(percentEncoded: false))
    }
    
    var owner: String? {
        usage.defaults.string(forKey: AppStorageKey.ownerUserID.key)
    }
    
    var keptSince: Date? {
        usage.defaults.object(forKey: AppStorageKey.keptDataSince.key) as? Date
    }
    
    init(isOnline: Bool = false, wipeGate: Gate? = nil) throws {
        let usage = try Usage()
        let icons = try TestPlace.folder().appending(path: "Icons")
        let imports = try TestPlace.folder().appending(path: "Imports.json")
        let history = ImportHistoryStore(url: imports)
        let transport = ScriptedTransport(server: server, wipeGate: wipeGate)
        let sync = SyncDevice.manager(usage.stack, transport, flags: flags, defaults: usage.defaults)
        let hooks = Self.hooks(log: log, stack: usage.stack, history: history)
        flags.isOnline = isOnline
        self.usage = usage
        self.icons = icons
        self.imports = imports
        self.history = history
        self.transport = transport
        self.sync = sync
        manager = usage.run { UserDataManager(sync: sync, images: RemoteImageStore(folder: icons), hooks: hooks) }
    }
    
    func signIn(_ userID: UUID, createdAt: Date = .distantPast, at now: Date = Usage.now) {
        usage.run(at: now) { manager.activate(userID: userID, createdAt: createdAt) }
    }
    
    func signOut(keepsFiles: Bool = false, at now: Date = Usage.now) {
        usage.run(at: now) { manager.deactivate(keepsFiles: keepsFiles) }
    }
    
    @discardableResult
    func fill() throws -> Asset {
        let asset = Asset(name: "Квартира", amount: 1_000_000, currencyCode: "RUB", category: .realEstate)
        try usage.assets.save(asset)
        try FileManager.default.createDirectory(at: icons, withIntermediateDirectories: true)
        try Data("icon".utf8).write(to: icons.appending(path: "icon"))
        return asset
    }
    
    func lockStore(_ isLocked: Bool) throws {
        let files = FileManager.default
        let folder = usage.url.deletingLastPathComponent().path(percentEncoded: false)
        try files.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder)
        for name in try files.contentsOfDirectory(atPath: folder) {
            try files.setAttributes([.posixPermissions: isLocked ? 0o400 : 0o600], ofItemAtPath: folder + "/" + name)
        }
        guard isLocked else { return }
        try files.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder)
    }
    
    @discardableResult
    func addImport() async -> UUID {
        let record = ImportRecord(spendIDs: [UUID()], incomeIDs: [], paymentIDs: [], id: UUID(), date: Usage.now, files: ["statement.pdf"])
        await history.add(record, from: history.generation)
        return record.id
    }
    
    func storedImports() async throws -> [UUID] {
        _ = await StorageQueue.value { true }
        return try JSONDecoder().decode([ImportRecord].self, from: Data(contentsOf: imports)).map(\.id)
    }
    
    func settingsFields() throws -> Set<String> {
        let row = try SyncOutbox(context: usage.stack.context).rows(for: [.settings])[.settings]
        return row.map { Set(SyncOutbox.stamps(of: $0).keys) } ?? []
    }
    
    private static func hooks(log: HookLog, stack: CoreDataStack, history: ImportHistoryStore) -> AccountHooks {
        AccountHooks(
            signedIn: { userID in
                log.calls.append(.signedIn(userID, hasRecords: stack.hasRecords(besides: [CategoryEntity.self])))
                history.load()
            },
            signedOut: { log.calls.append(.signedOut(hasRecords: stack.hasRecords(besides: [CategoryEntity.self]))) },
            clearDevice: {
                log.calls.append(.clearDevice)
                history.forget()
            },
            eraseHistory: { history.reset() },
            clearAssistant: { log.calls.append(.clearAssistant) },
            refreshLinks: { log.calls.append(.refreshLinks) },
            refreshGrants: { log.calls.append(.refreshGrants) }
        )
    }
}

@MainActor
@Observable
private final class HookLog {
    enum Call: Equatable {
        case signedIn(UUID, hasRecords: Bool)
        case signedOut(hasRecords: Bool)
        case clearDevice
        case clearAssistant
        case refreshLinks
        case refreshGrants
    }
    
    var calls: [Call] = []
}
