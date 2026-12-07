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
    
    private(set) var status: SyncStatus = .saved
    private(set) var isRestoring = false
    private(set) var pendingCount = 0
    private(set) var hasFailures = false
    private(set) var lastSyncedAt: Date?
    private(set) var isDataResetElsewhere = false
    private(set) var isUpdateRequired = false
    private(set) var isShowingUpdateNotice = false
    
    private var hasNeverPulled: Bool {
        guard stack.isReady, let state = try? SyncOutbox(context: stack.context).state() else { return false }
        return state.cursor == 0 && state.settingsAt == nil && !stack.hasRecords(besides: [CategoryEntity.self])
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
    
    private let stack: CoreDataStack
    private let transport: any SyncTransport
    private let settings: (any SyncSettings)?
    private let defaults: UserDefaults
    private let isOnline: @MainActor () -> Bool
    private let isEditing: @MainActor () -> Bool
    private let beginBackground: @MainActor () -> Void
    private let endBackground: @MainActor () -> Void
    private let debounce: Duration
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
        debounce: Duration = .seconds(3),
        isOnline: @escaping @MainActor () -> Bool,
        isEditing: @escaping @MainActor () -> Bool,
        beginBackground: @escaping @MainActor () -> Void = {},
        endBackground: @escaping @MainActor () -> Void = {}
    ) {
        self.stack = stack
        self.transport = transport
        self.settings = settings
        self.defaults = defaults
        self.debounce = debounce
        self.isOnline = isOnline
        self.isEditing = isEditing
        self.beginBackground = beginBackground
        self.endBackground = endBackground
        
        stack.onLocalChange { [weak self] in
            self?.localChanged()
        }
    }
    
    func start(userID: UUID) {
        guard self.userID != userID else { return }
        stop()
        self.userID = userID
        try? stack.prepareSync(model: ModelVersion.current.checksum)
        refreshPending()
        
        if hasNeverPulled, isOnline() {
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
        status = .saved
        refreshPending()
        endBackground()
    }
    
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
                epoch = try await transport.pull(after: 0, epoch: nil, settingsAt: nil, limit: 1).epoch
            }
            defaults.set(epoch, forKey: wipeKey)
            next = try await wipe(after: epoch)
        } catch {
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
    
    func dismissResetNotice() {
        isDataResetElsewhere = false
    }
    
    func dismissUpdateNotice() {
        isShowingUpdateNotice = false
    }
    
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
    }
    
    func settingsChanged(_ fields: Set<String>) {
        guard userID != nil else { return }
        try? stack.recordSettingsChange(fields)
    }
    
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
        
        if !force, pendingCount == 0, let lastPassAt, Date.now.timeIntervalSince(lastPassAt) < throttle {
            return
        }
        
        retryTask?.cancel()
        retryTask = nil
        runPass()
    }
    
    private func localChanged() {
        refreshPending()
        guard userID != nil, debounceTask == nil else { return }
        
        let generation = generation
        debounceTask = Task { [weak self, debounce] in
            try? await Task.sleep(for: debounce)
            guard let self, self.generation == generation, !Task.isCancelled else { return }
            debounceTask = nil
            request(force: true)
        }
    }
    
    private func restore() {
        isRestoring = true
        request(force: true)
        
        let generation = generation
        restoreTask = Task { [weak self, restoreLimit] in
            try? await Task.sleep(for: restoreLimit)
            guard let self, self.generation == generation else { return }
            isRestoring = false
        }
    }
    
    private func runPass(pushOnly: Bool = false) {
        guard pendingReset == nil, !isWiping, !isUpdateRequired else { return }
        
        if passTask != nil {
            needsRerun = true
            return
        }
        
        let generation = generation
        status = .saving
        
        passTask = Task { [weak self] in
            guard let self else { return }
            let pass = SyncPass(
                stack: stack,
                transport: transport,
                settings: settings,
                pushOnly: pushOnly,
                canApply: { [weak self] in
                    guard let self else { return false }
                    return isRestoring || !isEditing()
                },
                didApply: { [weak self] in self?.stack.notifyChanges() }
            ) { [weak self] in
                guard let self else { return false }
                return self.generation == generation && stack.isReady
            }
            
            do {
                _ = try await pass.run()
                guard self.generation == generation else { return }
                failures = 0
                lastSyncedAt = .now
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
                failures += 1
                scheduleRetry()
            }
            
            finishPass()
        }
    }
    
    private func finishPass() {
        passTask = nil
        lastPassAt = .now
        let wasRestoring = isRestoring
        isRestoring = false
        restoreTask?.cancel()
        restoreTask = nil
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
    }
    
    private func wipe(after epoch: Int64) async throws -> Int64 {
        do {
            return try await transport.wipe()
        } catch let error as SyncUpdateRequired {
            defaults.removeObject(forKey: wipeKey)
            throw error
        } catch {
            guard let page = try? await transport.pull(after: 0, epoch: nil, settingsAt: nil, limit: 1) else { throw error }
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
        
        guard (try? SyncOutbox(context: stack.context).state().epoch) != epoch else {
            resume()
            request(force: true)
            return true
        }
        
        do {
            try stack.resetData(epoch: epoch)
        } catch {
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
    
    private func requireUpdate(notifies: Bool) {
        isUpdateRequired = true
        if notifies, !hasShownUpdateNotice {
            isShowingUpdateNotice = true
        }
        hasShownUpdateNotice = true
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
        retryTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard let self, self.generation == generation, !Task.isCancelled else { return }
            retryTask = nil
            runPass()
        }
    }
    
    private func startPeriodic() {
        guard periodicTask == nil, userID != nil else { return }
        
        let generation = generation
        periodicTask = Task { [weak self, interval] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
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
