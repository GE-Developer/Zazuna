//
//  SyncManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class SyncManager {
    @ObservationIgnored var onReset: ((Bool) -> Void)?
    @ObservationIgnored var onRestored: (() -> Void)?
    @ObservationIgnored var onSettingsArrived: (() -> Void)?
    @ObservationIgnored var onChatsApplied: (() -> Void)?
    
    var hasServerSettings: Bool {
        syncState?.settingsAt != nil
    }
    
    private(set) var status: SyncStatus = .saved
    private(set) var isRestoring = false
    private(set) var restoredCount = 0
    private(set) var pendingCount = 0
    private(set) var hasFailures = false
    private(set) var isDataResetElsewhere = false
    private(set) var isUpdateRequired = false
    private(set) var isShowingUpdateNotice = false
    
    private var hasNeverPulled: Bool {
        guard let state = syncState else { return false }
        return state.epoch < 0 && state.cursor == 0 && state.settingsAt == nil && !stack.hasRecords(besides: [CategoryEntity.self])
    }
    
    private var syncState: SyncStateEntity? {
        guard stack.isReady else { return nil }
        return Log.sync.attempt("Sync state not read") { try SyncOutbox(context: stack.context).state() }
    }
    
    private var userID: UUID?
    private var generation = 0
    private var passTask: Task<Void, Never>?
    private var debounceTask: Task<Void, Never>?
    private var retryTask: Task<Void, Never>?
    private var restoreTask: Task<Void, Never>?
    private var periodicTask: Task<Void, Never>?
    private var needsRerun = false
    private var failures = 0
    private var lastPassAt: Date?
    private var pendingReset: Int64?
    private var isWiping = false
    private var hasShownUpdateNotice = false
    private var isSettingsArrivalPending = false
    
    private let stack: CoreDataStack
    private let transport: any SyncTransport
    private let settings: (any SyncSettings)?
    private let defaults: UserDefaults
    private let isOnline: @MainActor () -> Bool
    private let isEditing: @MainActor () -> Bool
    private let beginBackground: @MainActor () -> Void
    private let endBackground: @MainActor () -> Void
    private let now: @MainActor () -> Date
    private let sleep: Sleeper
    private let debounce: Duration = .seconds(3)
    private let throttle: TimeInterval = 30
    private let interval: Duration = .seconds(60)
    private let restoreLimit: Duration = .seconds(90)
    private let maxRetries = 5
    private let wipeKey = AppStorageKey.wipeRequested.key
    
    init(
        stack: CoreDataStack,
        transport: any SyncTransport,
        settings: (any SyncSettings)?,
        defaults: UserDefaults = .standard,
        now: @escaping @MainActor () -> Date = { AppDependencies.now },
        sleep: @escaping Sleeper = { try await Task.sleep(for: $0) },
        isOnline: @escaping @MainActor () -> Bool,
        isEditing: @escaping @MainActor () -> Bool,
        beginBackground: @escaping @MainActor () -> Void = {},
        endBackground: @escaping @MainActor () -> Void = {}
    ) {
        self.stack = stack
        self.transport = transport
        self.settings = settings
        self.defaults = defaults
        self.now = now
        self.sleep = sleep
        self.isOnline = isOnline
        self.isEditing = isEditing
        self.beginBackground = beginBackground
        self.endBackground = endBackground
        
        stack.onLocalChange { [weak self] in
            self?.localChanged()
        }
    }
}

// MARK: - Session
extension SyncManager {
    func start(userID: UUID) {
        guard self.userID != userID else { return }
        stop()
        self.userID = userID
        let isFirstPull = hasNeverPulled
        Log.sync.attempt("Failed changes not returned to the queue") { try stack.prepareSync() }
        refreshPending()
        
        if isFirstPull, isOnline() {
            restore()
        } else {
            request(force: true)
        }
        
        startPeriodic()
    }
    
    func stop() {
        generation += 1
        userID = nil
        [passTask, debounceTask, retryTask, restoreTask, periodicTask].forEach { $0?.cancel() }
        passTask = nil
        debounceTask = nil
        retryTask = nil
        restoreTask = nil
        periodicTask = nil
        needsRerun = false
        failures = 0
        lastPassAt = nil
        pendingReset = nil
        isWiping = false
        isRestoring = false
        isDataResetElsewhere = false
        isUpdateRequired = false
        isShowingUpdateNotice = false
        hasShownUpdateNotice = false
        isSettingsArrivalPending = false
        status = .saved
        refreshPending()
        endBackground()
    }
    
    private func restore() {
        isRestoring = true
        restoredCount = 0
        request(force: true)
        
        let generation = generation
        restoreTask = Task { [weak self, sleep, restoreLimit] in
            try? await sleep(restoreLimit)
            guard let self, self.generation == generation, !Task.isCancelled else { return }
            endRestore()
        }
    }
    
    @discardableResult
    private func endRestore() -> Bool {
        guard isRestoring else { return false }
        isRestoring = false
        restoreTask?.cancel()
        restoreTask = nil
        onRestored?()
        return true
    }
}

// MARK: - App events
extension SyncManager {
    func becameActive() {
        endBackground()
        
        if isUpdateRequired {
            isUpdateRequired = false
            request(force: true)
        } else {
            request(force: false)
        }
        startPeriodic()
    }
    
    func movedToBackground() {
        periodicTask?.cancel()
        periodicTask = nil
        guard pendingCount > 0, userID != nil, stack.isReady, pendingReset == nil, !isWiping, !isUpdateRequired else { return }
        debounceTask?.cancel()
        debounceTask = nil
        beginBackground()
        runPass(pushOnly: true)
        
        if passTask == nil {
            endBackground()
        }
    }
    
    func networkRestored() {
        request(force: true)
    }
    
    func sheetsClosed() {
        if let epoch = pendingReset, passTask == nil {
            performReset(to: epoch)
        } else {
            request(force: true)
        }
        
        reportSettingsArrival()
    }
    
    private func reportSettingsArrival() {
        guard isSettingsArrivalPending, !isEditing() else { return }
        isSettingsArrivalPending = false
        onSettingsArrived?()
    }
}

// MARK: - Local changes
extension SyncManager {
    func settingsChanged(_ fields: Set<String>) {
        guard userID != nil else { return }
        Log.sync.attempt("Settings change not queued") { try stack.recordSettingsChange(fields) }
    }
    
    private func localChanged() {
        refreshPending()
        guard userID != nil, debounceTask == nil else { return }
        
        let generation = generation
        debounceTask = Task { [weak self, sleep, debounce] in
            try? await sleep(debounce)
            guard let self, self.generation == generation, !Task.isCancelled else { return }
            debounceTask = nil
            request(force: true)
        }
    }
}

// MARK: - Passes
extension SyncManager {
    func flush() async {
        guard pendingReset == nil, !isWiping, !isUpdateRequired else { return }
        debounceTask?.cancel()
        debounceTask = nil
        
        if let running = passTask {
            running.cancel()
            await running.value
        }
        
        guard userID != nil, stack.isReady, stack.pendingChanges() > 0 else { return }
        runPass(pushOnly: true)
        await passTask?.value
    }
    
    func request(force: Bool) {
        guard userID != nil, stack.isReady, !isWiping, !isUpdateRequired else { return }
        
        if let epoch = pendingReset {
            if passTask == nil, !isEditing() {
                performReset(to: epoch)
            }
            return
        }
        
        if !force, pendingCount == 0, let lastPassAt, now().timeIntervalSince(lastPassAt) < throttle {
            return
        }
        
        retryTask?.cancel()
        retryTask = nil
        runPass()
    }
    
    private func runPass(pushOnly: Bool = false) {
        guard pendingReset == nil, !isWiping, !isUpdateRequired else { return }
        
        if passTask != nil {
            needsRerun = true
            return
        }
        
        let generation = generation
        let hadSettings = hasServerSettings
        status = .saving
        
        passTask = Task { [weak self] in
            guard let self else { return }
            var hasRestored = false
            let pass = SyncPass(
                stack: stack,
                transport: transport,
                settings: settings,
                pushOnly: pushOnly,
                canApply: { [weak self] in
                    guard let self else { return false }
                    return isRestoring || !isEditing()
                },
                didApply: { [weak self] in self?.stack.notifyChanges() },
                didApplyChats: { [weak self] in self?.onChatsApplied?() },
                didPullRecords: { [weak self] in hasRestored = self?.endRestore() ?? false },
                didReceive: { [weak self] count in self?.countRestored(count) }
            ) { [weak self] in
                guard let self else { return false }
                return self.generation == generation && stack.isReady
            }
            var keepsRestoring = false
            
            do {
                _ = try await pass.run()
                guard self.generation == generation else { return }
                failures = 0
            } catch let reset as SyncReset {
                guard self.generation == generation else { return }
                pendingReset = reset.epoch
            } catch is SyncUpdateRequired {
                guard self.generation == generation else { return }
                requireUpdate(notifies: true)
            } catch is CancellationError {
                guard self.generation == generation else { return }
            } catch {
                guard self.generation == generation else { return }
                Log.sync.failure("Pass failed", error)
                failures += 1
                scheduleRetry()
                keepsRestoring = isRestoring && (retryTask != nil || !isOnline()) && hasNeverPulled
            }
            
            finishPass(keepsRestoring: keepsRestoring, hadSettings: hadSettings || hasRestored)
        }
    }
    
    private func countRestored(_ count: Int) {
        guard isRestoring else { return }
        restoredCount += count
    }
    
    private func finishPass(keepsRestoring: Bool, hadSettings: Bool) {
        passTask = nil
        lastPassAt = now()
        let wasRestoring = isRestoring && !keepsRestoring
        
        if !keepsRestoring {
            isRestoring = false
            restoreTask?.cancel()
            restoreTask = nil
        }
        
        refreshPending()
        
        if let epoch = pendingReset {
            needsRerun = false
            if wasRestoring || !isEditing() {
                performReset(to: epoch)
            }
        } else if needsRerun {
            needsRerun = false
            runPass()
        }
        
        if passTask == nil {
            endBackground()
        }
        
        if wasRestoring {
            onRestored?()
        } else if !hadSettings, hasServerSettings {
            isSettingsArrivalPending = true
        }
        
        reportSettingsArrival()
    }
    
    private func suspend() {
        generation += 1
        [passTask, debounceTask, retryTask, periodicTask].forEach { $0?.cancel() }
        passTask = nil
        debounceTask = nil
        retryTask = nil
        periodicTask = nil
        needsRerun = false
    }
    
    private func resume() {
        startPeriodic()
        refreshPending()
    }
    
    private func scheduleRetry() {
        retryTask?.cancel()
        retryTask = nil
        guard failures <= maxRetries, isOnline() else { return }
        
        let generation = generation
        let delay = Duration.seconds(Int(pow(3, Double(failures))))
        retryTask = Task { [weak self, sleep] in
            try? await sleep(delay)
            guard let self, self.generation == generation, !Task.isCancelled else { return }
            retryTask = nil
            runPass()
        }
    }
    
    private func startPeriodic() {
        guard periodicTask == nil, userID != nil else { return }
        
        let generation = generation
        periodicTask = Task { [weak self, sleep, interval] in
            while !Task.isCancelled {
                try? await sleep(interval)
                guard let self, self.generation == generation, !Task.isCancelled else { return }
                request(force: false)
            }
        }
    }
    
    private func refreshPending() {
        pendingCount = stack.pendingChanges()
        hasFailures = stack.failedChanges() > 0
        
        if passTask != nil {
            status = .saving
        } else if isUpdateRequired {
            status = .updateRequired
        } else if hasFailures || (failures > 0 && isOnline()) {
            status = .failed
        } else if pendingCount > 0 {
            status = .waiting
        } else {
            status = .saved
        }
    }
}

// MARK: - Data reset
extension SyncManager {
    func wipeData() async throws {
        guard userID != nil, stack.isReady, !isWiping else { throw StoreFailure.unavailable }
        guard !isUpdateRequired else { throw SyncUpdateRequired() }
        guard isOnline() else { throw URLError(.notConnectedToInternet) }
        
        var epoch = try SyncOutbox(context: stack.context).state().epoch
        isWiping = true
        suspend()
        let generation = generation
        let next: Int64
        
        do {
            if epoch < 0 {
                epoch = try await transport.pull(after: 0, epoch: nil, settingsAt: nil, limit: 1, stream: .records).epoch
                guard self.generation == generation else { throw CancellationError() }
            }
            defaults.set(epoch, forKey: wipeKey)
            next = try await wipe(after: epoch)
        } catch {
            Log.sync.failure("Data not wiped", error)
            isWiping = false
            guard self.generation == generation else { throw error }
            if error is SyncUpdateRequired {
                requireUpdate(notifies: false)
            }
            resume()
            request(force: true)
            throw error
        }
        
        isWiping = false
        guard self.generation == generation else { throw CancellationError() }
        guard performReset(to: next, isLocal: true) else { throw StoreFailure.unavailable }
    }
    
    private func wipe(after epoch: Int64) async throws -> Int64 {
        do {
            return try await transport.wipe()
        } catch let error as SyncUpdateRequired {
            defaults.removeObject(forKey: wipeKey)
            throw error
        } catch {
            Log.sync.failure("Wipe not confirmed", error)
            guard let page = try? await transport.pull(after: 0, epoch: nil, settingsAt: nil, limit: 1, stream: .records) else { throw error }
            guard page.epoch > epoch else {
                defaults.removeObject(forKey: wipeKey)
                throw error
            }
            return page.epoch
        }
    }
    
    @discardableResult
    private func performReset(to epoch: Int64, isLocal: Bool? = nil) -> Bool {
        pendingReset = nil
        suspend()
        
        guard syncState?.epoch != epoch else {
            resume()
            request(force: true)
            return true
        }
        
        do {
            try stack.resetData(epoch: epoch)
        } catch {
            Log.sync.failure("Phone not reset after a wipe", error)
            failures += 1
            resume()
            scheduleRetry()
            return false
        }
        
        let requested = defaults.object(forKey: wipeKey) as? Int64
        defaults.removeObject(forKey: wipeKey)
        failures = 0
        lastPassAt = nil
        
        let isLocal = isLocal ?? requested.map { epoch > $0 } ?? false
        if !isLocal {
            isDataResetElsewhere = true
        }
        
        onReset?(isLocal)
        resume()
        request(force: true)
        return true
    }
}

// MARK: - Notices
extension SyncManager {
    func dismissResetNotice() {
        isDataResetElsewhere = false
    }
    
    func dismissUpdateNotice() {
        isShowingUpdateNotice = false
    }
    
    private func requireUpdate(notifies: Bool) {
        isUpdateRequired = true
        if notifies, !hasShownUpdateNotice {
            isShowingUpdateNotice = true
        }
        hasShownUpdateNotice = true
    }
}
