//
//  SyncPass.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData
import os

@MainActor
struct SyncPass {
    private struct Item {
        let change: SyncChange
        let row: SyncChangeEntity
        let revision: Int64
    }
    
    private struct SettingsItem {
        let row: SyncChangeEntity
        let revision: Int64
        let stamps: [String: Int64]
    }
    
    private struct Outgoing {
        var rows: [SyncChangeEntity] = []
        var settings: [String: SyncValue]?
        var settingsItems: [SettingsItem] = []
    }
    
    let stack: CoreDataStack
    let transport: any SyncTransport
    let settings: (any SyncSettings)?
    let pushOnly: Bool
    let canApply: () -> Bool
    let didApply: () -> Void
    let didApplyChats: () -> Void
    let didPullRecords: () -> Void
    let didReceive: (Int) -> Void
    let isCurrent: () -> Bool
    
    private let codec = SyncCodec()
    private let pageSize = 500
    private let chatPageSize = 25
    private let sliceSize = 100
    private let batchSize = 200
    private let pushByteCap = 1_500_000
    private let pushRounds = 4
    private let untouchedStamp: Int64 = 1
    private let identityKeys: Set<String> = ["kind", "preset"]
    private let deletedMark: SyncValue = .object(["deleted": .bool(true)])
    
    init(
        stack: CoreDataStack,
        transport: any SyncTransport,
        settings: (any SyncSettings)?,
        pushOnly: Bool = false,
        canApply: @escaping () -> Bool = { true },
        didApply: @escaping () -> Void = {},
        didApplyChats: @escaping () -> Void = {},
        didPullRecords: @escaping () -> Void = {},
        didReceive: @escaping (Int) -> Void = { _ in },
        isCurrent: @escaping () -> Bool
    ) {
        self.stack = stack
        self.transport = transport
        self.settings = settings
        self.pushOnly = pushOnly
        self.canApply = canApply
        self.didApply = didApply
        self.didApplyChats = didApplyChats
        self.didPullRecords = didPullRecords
        self.didReceive = didReceive
        self.isCurrent = isCurrent
    }
    
    func run() async throws -> Bool {
        do {
            return try await runSteps()
        } catch {
            stack.context.rollback()
            throw error
        }
    }
    
    func pull(_ stream: SyncStream = .records) async throws -> Bool {
        let isRecords = stream == .records
        let notify = isRecords ? didApply : didApplyChats
        var changed = false
        defer {
            if changed {
                notify()
            }
        }
        
        while true {
            try check()
            guard canApply() else { return changed }
            
            let state = try state()
            let epoch = state.epoch >= 0 ? state.epoch : nil
            let page = try await transport.pull(
                after: state[keyPath: cursor(of: stream)],
                epoch: epoch,
                settingsAt: isRecords ? state.settingsAt : nil,
                limit: isRecords ? pageSize : chatPageSize,
                stream: stream
            )
            try check()
            
            if page.reset {
                throw SyncReset(epoch: page.epoch)
            }
            
            guard canApply() else {
                try adopt(page.epoch)
                return changed
            }
            
            let rows = order(latest(of: page.rows))
            let slices = rows.isEmpty ? [[]] : rows.chunked(into: sliceSize)
            
            for (index, slice) in slices.enumerated() {
                if index > 0 {
                    await Task.yield()
                    try check()
                    guard canApply() else { return changed }
                }
                
                if try apply(slice, of: page, stream: stream, isFirst: index == 0, isLast: index == slices.count - 1) {
                    changed = true
                }
            }
            
            if isRecords {
                didReceive(page.rows.filter { !$0.deleted }.count)
            }
            await Task.yield()
            try check()
            guard !page.more else { continue }
            guard canApply() else { return changed }
            
            if try await retryParked() {
                changed = true
            }
            return changed
        }
    }
    
    func push() async throws -> Bool {
        var changed = false
        var changedChats = false
        defer {
            if changed {
                didApply()
            }
            
            if changedChats {
                didApplyChats()
            }
        }
        
        for _ in 0..<pushRounds {
            try check()
            let epoch = try state().epoch
            guard epoch >= 0 else { break }
            
            let rows = try SyncOutbox(context: stack.context).all().filter { !$0.isFailed }
            guard !rows.isEmpty else { break }
            
            let outgoing = try outgoing(rows)
            try stack.save(mode: .untracked)
            guard !outgoing.rows.isEmpty || outgoing.settings != nil else { break }
            
            var needsRound = false
            let chunks = outgoing.rows.isEmpty ? [[]] : outgoing.rows.chunked(into: batchSize)
            
            for (index, chunk) in chunks.enumerated() {
                let items = try build(chunk)
                try stack.save(mode: .untracked)
                let batches = items.isEmpty ? [[]] : SyncPushSizer.batches(of: items, cap: pushByteCap, change: { $0.change })
                
                for (part, batch) in batches.enumerated() {
                    let sentSettings = index == 0 && part == 0 ? outgoing.settings : nil
                    guard !batch.isEmpty || sentSettings != nil else { continue }
                    
                    let settingsAt = try state().settingsAt
                    let response = try await transport.push(batch.map(\.change), settings: sentSettings, epoch: epoch, settingsAt: settingsAt)
                    try check()
                    
                    if response.reset {
                        throw SyncReset(epoch: response.epoch)
                    }
                    
                    let applier = SyncApplier(context: stack.context)
                    let isApplying = canApply()
                    var settingsChanged = false
                    
                    for result in response.results {
                        if try handle(result, in: batch, applier: applier, isApplying: isApplying) {
                            needsRound = true
                        }
                    }
                    
                    try raiseClock(to: response.results.compactMap { $0.stamps?.values.max() }.max())
                    
                    if sentSettings != nil {
                        settle(outgoing.settingsItems, rejected: Set(response.rejected))
                    }
                    
                    if isApplying, let settingsRow = response.settings {
                        settingsChanged = try applySettings(settingsRow, with: applier)
                    }
                    
                    try stack.save(mode: .remote(deleted: applier.deleted))
                    
                    if applier.didChange || settingsChanged {
                        changed = true
                    }
                    
                    if applier.didChange, batch.contains(where: { SyncEntity(rawValue: $0.change.entity)?.stream == .chats }) {
                        changedChats = true
                    }
                }
            }
            
            guard needsRound else { break }
        }
        
        return changed || changedChats
    }
    
    // MARK: - Steps
    
    private func runSteps() async throws -> Bool {
        var changed = false
        
        if try state().epoch < 0, try await pull() {
            changed = true
        }
        
        if try await push() {
            changed = true
        }
        
        guard !pushOnly else { return changed }
        
        if try await pull() {
            changed = true
        }
        
        didPullRecords()
        
        if try await pullChats() {
            changed = true
        }
        
        if try SyncOutbox(context: stack.context).count() > 0, try await push() {
            changed = true
        }
        
        return changed
    }
    
    private func pullChats() async throws -> Bool {
        do {
            return try await pull(.chats)
        } catch let error where error is SyncReset || error is CancellationError || error is SyncUpdateRequired {
            throw error
        } catch {
            Log.sync.failure("Chats not pulled", error)
            stack.context.rollback()
            return false
        }
    }
    
    private func check() throws {
        guard isCurrent(), !Task.isCancelled else { throw CancellationError() }
    }
    
    private func state() throws -> SyncStateEntity {
        try SyncOutbox(context: stack.context).state()
    }
    
    private func cursor(of stream: SyncStream) -> ReferenceWritableKeyPath<SyncStateEntity, Int64> {
        stream == .records ? \.cursor : \.chatCursor
    }
    
    private func adopt(_ epoch: Int64) throws {
        let state = try state()
        guard state.epoch < 0 else { return }
        state.epoch = epoch
        try stack.save(mode: .untracked)
    }
    
    private func raiseClock(to stamp: Int64?) throws {
        guard let stamp else { return }
        let state = try state()
        if stamp > state.clock {
            state.clock = stamp
        }
    }
    
    // MARK: - Pulling
    
    private func apply(_ rows: [SyncRow], of page: SyncPage, stream: SyncStream, isFirst: Bool, isLast: Bool) throws -> Bool {
        let state = try state()
        let applier = SyncApplier(context: stack.context)
        var settingsChanged = false
        
        if isFirst {
            if state.epoch < 0 {
                state.epoch = page.epoch
            }
            
            if stream == .records, let settingsRow = page.settings {
                settingsChanged = try applySettings(settingsRow, with: applier)
            }
        }
        
        try applier.apply(rows)
        try raiseClock(to: rows.map(\.newestStamp).max())
        
        if isLast, let last = page.rows.last?.seq {
            state[keyPath: cursor(of: stream)] = last
        }
        
        try stack.save(mode: .remote(deleted: applier.deleted))
        return applier.didChange || settingsChanged
    }
    
    private func applySettings(_ row: SyncSettingsRow, with applier: SyncApplier) throws -> Bool {
        let outbox = SyncOutbox(context: stack.context)
        let pending = try outbox.rows(for: [.settings])[.settings].map { SyncOutbox.stamps(of: $0) } ?? [:]
        let before = settings?.syncFields
        var protected = Set(pending.keys)
        
        if protected.contains(SyncSettingsField.nameDefault) {
            protected.insert(SyncSettingsField.name)
        }
        
        settings?.applySync(row.fields.filter { !protected.contains($0.key) })
        
        var rows: [SyncRow] = []
        
        for (key, value) in row.categories {
            guard let id = UUID(uuidString: key) else { continue }
            
            if value == deletedMark {
                rows.append(SyncRow(entity: SyncEntity.category.rawValue, id: id, payload: [:], stamps: [:], deleted: true, deletedStamp: .max, seq: 0))
            } else if let object = value.object, let fields = completedCategory(object) {
                rows.append(SyncRow(entity: SyncEntity.category.rawValue, id: id, payload: fields, stamps: [:], deleted: false, deletedStamp: nil, seq: 0))
            }
        }
        
        try applier.apply(rows)
        try state().settingsAt = row.updatedAt
        return settings?.syncFields != before
    }
    
    private func completedCategory(_ object: [String: SyncValue]) -> [String: SyncValue]? {
        guard let kind = object["kind"]?.string.flatMap({ CategoryKind(rawValue: $0) }) else { return nil }
        let preset = object["preset"]?.string.flatMap { DefaultCategory(rawValue: $0) }
        let seedOrder = preset.flatMap { DefaultCategory.presets(for: kind).firstIndex(of: $0) }
        var fields = object.filter { $0.key != "deleted" }
        
        fields["kind"] = .string(kind.rawValue)
        fields["preset"] = fields["preset"] ?? .null
        fields["customName"] = fields["customName"] ?? .null
        fields["colorSlot"] = fields["colorSlot"] ?? .null
        fields["sortOrder"] = fields["sortOrder"] ?? .int(Int64(seedOrder ?? 0))
        return fields
    }
    
    private func retryParked() async throws -> Bool {
        var changed = false
        
        for (index, keys) in try SyncOutbox(context: stack.context).parkedKeys().chunked(into: sliceSize).enumerated() {
            if index > 0 {
                await Task.yield()
                try check()
                guard canApply() else { return changed }
            }
            
            let applier = SyncApplier(context: stack.context)
            try applier.retryParked(among: Set(keys))
            try stack.save(mode: .remote(deleted: applier.deleted))
            
            if applier.didChange {
                changed = true
            }
        }
        
        return changed
    }
    
    private func latest(of rows: [SyncRow]) -> [SyncRow] {
        Array(Dictionary(rows.map { ($0.key, $0) }) { first, second in first.seq > second.seq ? first : second }.values)
    }
    
    private func order(_ rows: [SyncRow]) -> [SyncRow] {
        let rank: (SyncRow) -> Int = { SyncEntity(rawValue: $0.entity)?.rank ?? -1 }
        let live = rows.filter { !$0.deleted }.sorted { (rank($0), $0.seq) < (rank($1), $1.seq) }
        let gone = rows.filter(\.deleted).sorted { (rank($1), $0.seq) < (rank($0), $1.seq) }
        return live + gone
    }
    
    // MARK: - Pushing
    
    private func outgoing(_ rows: [SyncChangeEntity]) throws -> Outgoing {
        let outbox = SyncOutbox(context: stack.context)
        let category = SyncEntity.category.rawValue
        var outgoing = Outgoing()
        var payload: [String: SyncValue] = [:]
        
        outgoing.rows = ordered(rows.filter { $0.recordType != category && outbox.key(of: $0) != .settings })
        
        if let settings, let row = rows.first(where: { outbox.key(of: $0) == .settings }) {
            let stamps = SyncOutbox.stamps(of: row)
            let current = settings.syncFields
            var data: [String: SyncValue] = [:]
            
            for key in stamps.keys {
                let value = current[key] ?? .null
                if key.hasPrefix(SyncSettingsField.dataPrefix) {
                    data[String(key.dropFirst(SyncSettingsField.dataPrefix.count))] = value
                } else {
                    payload[key] = value
                }
            }
            
            if !data.isEmpty {
                payload[SyncSettingsField.data] = .object(data)
            }
            
            outgoing.settingsItems.append(SettingsItem(row: row, revision: row.revision, stamps: stamps))
        }
        
        let categoryRows = rows.filter { $0.recordType == category }
        
        if !categoryRows.isEmpty {
            let objects = try objects(for: categoryRows.compactMap { outbox.key(of: $0) })
            var categories: [String: SyncValue] = [:]
            
            for row in categoryRows {
                guard let key = outbox.key(of: row), let kind = SyncChangeKind(rawValue: row.kind ?? "") else {
                    stack.context.delete(row)
                    continue
                }
                
                let id = key.id.uuidString.lowercased()
                let stamps = SyncOutbox.stamps(of: row)
                
                if kind == .delete {
                    categories[id] = deletedMark
                } else if let object = objects[key] {
                    var keys = kind == .insert ? codec.allKeys(of: object, as: .category).union(stamps.keys) : Set(stamps.keys)
                    keys.formUnion(identityKeys)
                    categories[id] = .object(Dictionary(uniqueKeysWithValues: keys.map { ($0, codec.value(of: $0, in: object, as: .category)) }))
                } else {
                    stack.context.delete(row)
                    continue
                }
                
                outgoing.settingsItems.append(SettingsItem(row: row, revision: row.revision, stamps: stamps))
            }
            
            if !categories.isEmpty {
                payload[SyncSettingsField.categories] = .object(categories)
            }
        }
        
        if !payload.isEmpty {
            outgoing.settings = payload
        }
        
        return outgoing
    }
    
    private func settle(_ items: [SettingsItem], rejected: Set<String>) {
        for item in items where !item.row.isDeleted {
            if isRejected(item.row, by: rejected) {
                fail(item.row)
                continue
            }
            
            guard item.row.revision != item.revision else {
                stack.context.delete(item.row)
                continue
            }
            
            let remaining = SyncOutbox.stamps(of: item.row).filter { key, stamp in stamp > (item.stamps[key] ?? 0) }
            
            if remaining.isEmpty, item.row.kind != SyncChangeKind.delete.rawValue {
                stack.context.delete(item.row)
            } else if item.row.kind != SyncChangeKind.delete.rawValue {
                item.row.kind = SyncChangeKind.patch.rawValue
                SyncOutbox.setStamps(remaining, of: item.row)
            }
        }
    }
    
    private func isRejected(_ row: SyncChangeEntity, by rejected: Set<String>) -> Bool {
        guard !rejected.contains(SyncSettingsField.rejectedAll) else { return true }
        guard row.recordType == SyncEntity.category.rawValue, let id = row.recordID else { return false }
        return rejected.contains(SyncSettingsField.categories)
            || rejected.contains(SyncSettingsField.categoriesPrefix + id.uuidString.lowercased())
    }
    
    private func ordered(_ rows: [SyncChangeEntity]) -> [SyncChangeEntity] {
        let ranked = rows.map { row in
            (row: row, rank: SyncEntity(rawValue: row.recordType ?? "")?.rank ?? -1, isDelete: row.kind == SyncChangeKind.delete.rawValue)
        }
        return ranked.filter { !$0.isDelete }.sorted { $0.rank < $1.rank }.map(\.row)
            + ranked.filter(\.isDelete).sorted { $0.rank > $1.rank }.map(\.row)
    }
    
    private func build(_ rows: [SyncChangeEntity]) throws -> [Item] {
        let outbox = SyncOutbox(context: stack.context)
        let live = rows.filter { !$0.isDeleted && $0.managedObjectContext != nil }
        let objects = try objects(for: live.filter { $0.kind != SyncChangeKind.delete.rawValue }.compactMap { outbox.key(of: $0) })
        var items: [Item] = []
        
        for row in ordered(live) {
            guard
                let key = outbox.key(of: row),
                let entity = SyncEntity(rawValue: key.type),
                let kind = SyncChangeKind(rawValue: row.kind ?? "")
            else {
                stack.context.delete(row)
                continue
            }
            
            let stamps = SyncOutbox.stamps(of: row)
            
            if kind == .delete {
                let change = SyncChange(entity: key.type, id: key.id, kind: .delete, stamp: row.stamp, fields: nil, stamps: nil)
                items.append(Item(change: change, row: row, revision: row.revision))
                continue
            }
            
            guard let object = objects[key] else {
                stack.context.delete(row)
                continue
            }
            
            let keys = kind == .insert ? codec.allKeys(of: object, as: entity).union(stamps.keys) : Set(stamps.keys)
            let fields = Dictionary(uniqueKeysWithValues: keys.map { ($0, codec.value(of: $0, in: object, as: entity)) })
            let born = row.insertStamp
            let fieldStamps = Dictionary(uniqueKeysWithValues: fields.keys.map { ($0, stamps[$0] ?? born) })
            let change = SyncChange(
                entity: key.type,
                id: key.id,
                kind: kind,
                stamp: kind == .insert ? born : row.stamp,
                fields: fields,
                stamps: fieldStamps
            )
            items.append(Item(change: change, row: row, revision: row.revision))
        }
        
        return items
    }
    
    private func handle(_ result: SyncResult, in batch: [Item], applier: SyncApplier, isApplying: Bool) throws -> Bool {
        guard result.index >= 1, result.index <= batch.count else { return false }
        
        let item = batch[result.index - 1]
        let row = item.row
        let key = item.change.key
        let isUnchanged = !row.isDeleted && row.revision == item.revision
        
        switch result.status {
        case .applied:
            if isUnchanged {
                stack.context.delete(row)
            } else {
                keepNewer(than: item.change, in: row)
            }
        case .partial, .stale:
            guard isApplying else {
                let isAlive = item.change.kind == .delete && result.deleted == false
                if isUnchanged, !isAlive { stack.context.delete(row) }
                return false
            }
            
            if result.deleted == true {
                if isUnchanged || item.change.kind != .delete { stack.context.delete(row) }
                if item.change.kind != .delete { applier.remove(key) }
            } else if let payload = result.payload, let stamps = result.stamps {
                let values = SyncRow.values(payload, stamps: stamps)
                if item.change.kind == .delete {
                    stack.context.delete(row)
                    try applyServer(values, stamps: stamps, key: key, seq: result.seq, pending: nil, applier: applier)
                } else {
                    try applyServer(values, stamps: stamps, key: key, seq: result.seq, pending: row.isDeleted ? nil : row, applier: applier)
                }
            } else if isUnchanged {
                stack.context.delete(row)
            }
        case .deleted:
            guard isApplying else {
                if isUnchanged { stack.context.delete(row) }
                return false
            }
            stack.context.delete(row)
            applier.remove(key)
        case .missing:
            guard !row.isDeleted, let entity = SyncEntity(rawValue: key.type), let object = try objects(for: [key])[key] else { return false }
            var stamps = SyncOutbox.stamps(of: row)
            for field in codec.allKeys(of: object, as: entity) where stamps[field] == nil {
                stamps[field] = untouchedStamp
            }
            row.kind = SyncChangeKind.insert.rawValue
            row.insertStamp = row.stamp
            SyncOutbox.setStamps(stamps, of: row)
            return true
        case .invalid:
            if !row.isDeleted { fail(row) }
        }
        
        return false
    }
    
    private func fail(_ row: SyncChangeEntity) {
        row.isFailed = true
        Log.sync.error("Change rejected by the server: \(row.recordType ?? "", privacy: .public)")
    }
    
    private func keepNewer(than change: SyncChange, in row: SyncChangeEntity) {
        guard !row.isDeleted, row.kind != SyncChangeKind.delete.rawValue, change.kind != .delete else { return }
        
        let sent = change.stamps ?? [:]
        let remaining = SyncOutbox.stamps(of: row).filter { field, stamp in stamp > (sent[field] ?? 0) }
        
        if remaining.isEmpty {
            stack.context.delete(row)
            return
        }
        
        row.kind = SyncChangeKind.patch.rawValue
        SyncOutbox.setStamps(remaining, of: row)
    }
    
    private func applyServer(
        _ values: [String: SyncValue],
        stamps: [String: Int64],
        key: SyncKey,
        seq: Int64?,
        pending: SyncChangeEntity?,
        applier: SyncApplier
    ) throws {
        let row = SyncRow(
            entity: key.type,
            id: key.id,
            payload: values,
            stamps: stamps,
            deleted: false,
            deletedStamp: nil,
            seq: seq ?? 0
        )
        try applier.upsert(row, pending: pending)
    }
    
    // MARK: - Fetching
    
    private func objects(for keys: [SyncKey]) throws -> [SyncKey: NSManagedObject] {
        var objects: [SyncKey: NSManagedObject] = [:]
        
        for (type, group) in Dictionary(grouping: keys, by: \.type) {
            guard let entity = SyncEntity(rawValue: type) else { continue }
            
            for ids in group.map(\.id).chunked(into: batchSize * 5) {
                let request = NSFetchRequest<NSManagedObject>(entityName: entity.entityName)
                request.predicate = NSPredicate(format: "id IN %@", ids.map { $0 as NSUUID })
                
                for object in try stack.context.fetch(request) {
                    guard let id = object.value(forKey: "id") as? UUID else { continue }
                    objects[SyncKey(type: type, id: id)] = object
                }
            }
        }
        
        return objects
    }
}
