//
//  SyncPass.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData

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
    var pushOnly = false
    var canApply: () -> Bool = { true }
    var didApply: () -> Void = {}
    let isCurrent: () -> Bool
    
    private let codec = SyncCodec()
    private let pageSize = 500
    private let batchSize = 200
    private let pushRounds = 4
    private let untouchedStamp: Int64 = 1
    private let identityKeys: Set<String> = ["kind", "preset"]
    private let deletedMark: SyncValue = .object(["deleted": .bool(true)])
    private let idSeparator: Character = ","
    
    func run() async throws -> Bool {
        do {
            return try await runSteps()
        } catch {
            stack.context.rollback()
            throw error
        }
    }
    
    func pull() async throws -> Bool {
        var changed = false
        defer {
            if changed {
                didApply()
            }
        }
        
        while true {
            try check()
            guard canApply() else { return changed }
            
            let state = try state()
            let epoch = state.epoch >= 0 ? state.epoch : nil
            let page = try await transport.pull(after: state.cursor, epoch: epoch, settingsAt: state.settingsAt, limit: pageSize)
            try check()
            
            if page.reset {
                throw SyncReset(epoch: page.epoch)
            }
            
            guard canApply() else {
                try adopt(page.epoch)
                return changed
            }
            
            if try apply(page) {
                changed = true
            }
            
            await Task.yield()
            try check()
            guard !page.more else { continue }
            
            if try retryParked() {
                changed = true
            }
            return changed
        }
    }
    
    func push() async throws -> Bool {
        var changed = false
        defer {
            if changed {
                didApply()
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
                let sentSettings = index == 0 ? outgoing.settings : nil
                let batch = try build(chunk)
                try stack.save(mode: .untracked)
                guard !batch.isEmpty || sentSettings != nil else { continue }
                
                let settingsAt = try state().settingsAt
                let response = try await transport.push(batch.map(\.change), settings: sentSettings, epoch: epoch, settingsAt: settingsAt)
                try check()
                
                if response.reset {
                    throw SyncReset(epoch: response.epoch)
                }
                
                let applier = try makeApplier()
                let isApplying = canApply()
                
                for result in response.results {
                    if try handle(result, in: batch, applier: applier, isApplying: isApplying) {
                        needsRound = true
                    }
                    try raiseClock(to: result.stamps?.values.max())
                }
                
                if sentSettings != nil {
                    settle(outgoing.settingsItems, rejected: Set(response.rejected))
                }
                
                if isApplying, let settingsRow = response.settings {
                    try applySettings(settingsRow, with: applier)
                }
                
                try stack.save(mode: .remote(deleted: applier.deleted))
                
                if applier.didChange || (isApplying && response.settings != nil) {
                    changed = true
                }
            }
            
            guard needsRound else { break }
        }
        
        return changed
    }
    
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
        
        if try SyncOutbox(context: stack.context).count() > 0, try await push() {
            changed = true
        }
        
        return changed
    }
    
    private func state() throws -> SyncStateEntity {
        try SyncOutbox(context: stack.context).state()
    }
    
    private func adopt(_ epoch: Int64) throws {
        let state = try state()
        guard state.epoch < 0 else { return }
        state.epoch = epoch
        try stack.save(mode: .untracked)
    }
    
    private func makeApplier() throws -> SyncApplier {
        let applier = SyncApplier(context: stack.context)
        applier.knownDeleted = Set(try deletedCategories().map { SyncKey(type: SyncEntity.category.rawValue, id: $0) })
        return applier
    }
    
    private func apply(_ page: SyncPage) throws -> Bool {
        let state = try state()
        
        if state.epoch < 0 {
            state.epoch = page.epoch
        }
        
        let applier = try makeApplier()
        
        if let settingsRow = page.settings {
            try applySettings(settingsRow, with: applier)
        }
        
        if let last = page.rows.last?.seq {
            let latest = Dictionary(page.rows.map { ($0.key, $0) }) { first, second in first.seq > second.seq ? first : second }
            try applier.apply(order(Array(latest.values)))
            state.cursor = last
            try raiseClock(to: page.rows.map(\.newestStamp).max())
        }
        
        try stack.save(mode: .remote(deleted: applier.deleted))
        return applier.didChange || page.settings != nil
    }
    
    private func applySettings(_ row: SyncSettingsRow, with applier: SyncApplier) throws {
        let outbox = SyncOutbox(context: stack.context)
        let pending = try outbox.rows(for: [.settings])[.settings].map { SyncOutbox.stamps(of: $0) } ?? [:]
        var protected = Set(pending.keys)
        
        if protected.contains(SyncSettingsField.nameDefault) {
            protected.insert(SyncSettingsField.name)
        }
        
        settings?.applySync(row.fields.filter { !protected.contains($0.key) })
        
        var deleted = Set(try deletedCategories())
        var rows: [SyncRow] = []
        
        for (key, value) in row.categories {
            guard let id = UUID(uuidString: key) else { continue }
            
            if value == deletedMark {
                deleted.insert(id)
                rows.append(SyncRow(entity: SyncEntity.category.rawValue, id: id, payload: [:], stamps: [:], deleted: true, deletedStamp: .max, seq: 0))
            } else if let object = value.object, let fields = completedCategory(object) {
                rows.append(SyncRow(entity: SyncEntity.category.rawValue, id: id, payload: fields, stamps: [:], deleted: false, deletedStamp: nil, seq: 0))
            }
        }
        
        applier.knownDeleted.formUnion(deleted.map { SyncKey(type: SyncEntity.category.rawValue, id: $0) })
        try applier.apply(rows)
        
        let state = try state()
        state.deletedCategories = deleted.map { $0.uuidString.lowercased() }.sorted().joined(separator: String(idSeparator))
        state.settingsAt = row.updatedAt
    }
    
    private func completedCategory(_ object: [String: SyncValue]) -> [String: SyncValue]? {
        guard let kind = object["kind"]?.string.flatMap(CategoryKind.init(rawValue:)) else { return nil }
        let preset = object["preset"]?.string.flatMap(DefaultCategory.init(rawValue:))
        let seedOrder = preset.flatMap { DefaultCategory.presets(for: kind).firstIndex(of: $0) }
        var fields = object.filter { $0.key != "deleted" }
        
        fields["kind"] = .string(kind.rawValue)
        fields["preset"] = fields["preset"] ?? .null
        fields["customName"] = fields["customName"] ?? .null
        fields["colorSlot"] = fields["colorSlot"] ?? .null
        fields["sortOrder"] = fields["sortOrder"] ?? .int(Int64(seedOrder ?? 0))
        return fields
    }
    
    private func deletedCategories() throws -> [UUID] {
        (try state().deletedCategories ?? "").split(separator: idSeparator).compactMap { UUID(uuidString: String($0)) }
    }
    
    private func retryParked() throws -> Bool {
        let applier = try makeApplier()
        try applier.retryParked()
        try stack.save(mode: .remote(deleted: applier.deleted))
        return applier.didChange
    }
    
    private func check() throws {
        guard isCurrent(), !Task.isCancelled else { throw CancellationError() }
    }
    
    private func raiseClock(to stamp: Int64?) throws {
        guard let stamp else { return }
        let state = try state()
        if stamp > state.clock {
            state.clock = stamp
        }
    }
    
    private func order(_ rows: [SyncRow]) -> [SyncRow] {
        let rank: (SyncRow) -> Int = { SyncEntity(rawValue: $0.entity)?.rank ?? -1 }
        let live = rows.filter { !$0.deleted }.sorted { (rank($0), $0.seq) < (rank($1), $1.seq) }
        let gone = rows.filter(\.deleted).sorted { (rank($1), $0.seq) < (rank($0), $1.seq) }
        return live + gone
    }
    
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
                item.row.isFailed = true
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
        let rank: (SyncChangeEntity) -> Int = { SyncEntity(rawValue: $0.recordType ?? "")?.rank ?? -1 }
        let isDelete: (SyncChangeEntity) -> Bool = { $0.kind == SyncChangeKind.delete.rawValue }
        return rows.filter { !isDelete($0) }.sorted { rank($0) < rank($1) }
            + rows.filter { isDelete($0) }.sorted { rank($0) > rank($1) }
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
            let born = row.insertStamp > 0 ? row.insertStamp : row.stamp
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
            if !row.isDeleted { row.isFailed = true }
        }
        
        return false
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
