//
//  MemorySyncServer.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

actor MemorySyncServer: SyncTransport {
    struct Record {
        var payload: [String: SyncValue] = [:]
        var stamps: [String: Int64] = [:]
        var deleted = false
        var deletedStamp: Int64?
        var born: Int64 = 0
        var seq: Int64 = 0
    }
    
    struct Settings {
        var name: String?
        var categories: [String: SyncValue] = [:]
        var base: String?
        var entry: String?
        var data: [String: SyncValue] = [:]
        var epoch: Int64 = 0
        var version = 0
    }
    
    var knownEntities: Set<String> {
        entities
    }
    
    private(set) var records: [SyncKey: Record] = [:]
    private(set) var settings = Settings()
    private(set) var pushes = 0
    private(set) var calls: [String] = []
    private(set) var streams: [SyncStream] = []
    private var seq: Int64 = 0
    private var categoryLimit = 262_144
    private var requiresUpdate = false
    private var failsChatPulls = false
    private var entities: Set<String> = ["payment", "paymentCharge", "spend", "incomePlan", "goal", "goalMove", "asset", "assetEntry", "debt", "debtPayment", "balance", "chat", "chatMessage"]
    private let deletedMark: SyncValue = .object(["deleted": .bool(true)])
    private let callLimit = 2_097_152
    
    func record(_ type: String, _ id: UUID) -> Record? {
        records[SyncKey(type: type, id: id)]
    }
    
    func pull(after cursor: Int64, epoch: Int64?, settingsAt: String?, limit: Int, stream: SyncStream) async throws -> SyncPage {
        calls.append("pull")
        streams.append(stream)
        guard !requiresUpdate else { throw SyncUpdateRequired() }
        guard !failsChatPulls || stream == .records else { throw URLError(.badServerResponse) }
        
        if let epoch, epoch != settings.epoch {
            return SyncPage(epoch: settings.epoch, reset: true, rows: [], more: false, settings: nil)
        }
        
        let candidates = records
            .filter { $0.value.seq > cursor && SyncEntity(rawValue: $0.key.type)?.stream == stream }
            .sorted { $0.value.seq < $1.value.seq }
        let rows = candidates.prefix(limit).map { key, record in
            SyncRow(entity: key.type, id: key.id, payload: record.payload, stamps: record.stamps, deleted: record.deleted, deletedStamp: record.deletedStamp, seq: record.seq)
        }
        
        return SyncPage(
            epoch: settings.epoch,
            reset: false,
            rows: rows,
            more: candidates.count > limit,
            settings: stream == .chats || settingsAt == stamp ? nil : settingsRow
        )
    }
    
    func push(_ changes: [SyncChange], settings payload: [String: SyncValue]?, epoch: Int64, settingsAt: String?) async throws -> SyncPushResponse {
        pushes += 1
        calls.append("push")
        guard !requiresUpdate else { throw SyncUpdateRequired() }
        guard try JSONEncoder().encode(changes).count <= callLimit else { throw URLError(.dataLengthExceedsMaximum) }
        
        guard epoch == settings.epoch else {
            return SyncPushResponse(epoch: settings.epoch, reset: true, results: [], settings: nil, rejected: [])
        }
        
        let rejected = payload.map(merge) ?? []
        let results = changes.enumerated().map { index, change in apply(change, index: index + 1) }
        let returnsSettings = payload != nil || settingsAt != stamp
        return SyncPushResponse(epoch: settings.epoch, reset: false, results: results, settings: returnsSettings ? settingsRow : nil, rejected: rejected)
    }
    
    func wipe() async throws -> Int64 {
        calls.append("wipe")
        guard !requiresUpdate else { throw SyncUpdateRequired() }
        records = [:]
        settings.categories = [:]
        settings.epoch += 1
        settings.version += 1
        return settings.epoch
    }
    
    func inject(_ changes: [SyncChange]) async throws -> SyncPushResponse {
        try await push(changes, settings: nil, epoch: settings.epoch, settingsAt: nil)
    }
    
    func touchSettings(_ change: @Sendable (inout Settings) -> Void) {
        change(&settings)
        settings.version += 1
    }
    
    func limitCategories(to bytes: Int) {
        categoryLimit = bytes
    }
    
    func requireUpdate(_ value: Bool) {
        requiresUpdate = value
    }
    
    func refuse(_ entity: String) {
        entities.remove(entity)
    }
    
    func allow(_ entity: String) {
        entities.insert(entity)
    }
    
    func failChatPulls(_ value: Bool) {
        failsChatPulls = value
    }
    
    private var stamp: String {
        "v\(settings.version)"
    }
    
    private var settingsRow: SyncSettingsRow {
        SyncSettingsRow(
            name: settings.name,
            categories: settings.categories,
            baseCurrency: settings.base,
            entryCurrency: settings.entry,
            data: settings.data,
            updatedAt: stamp
        )
    }
    
    private func merge(_ payload: [String: SyncValue]) -> [String] {
        let before = settingsRow
        var rejected: [String] = []
        let pattern = /^[A-Z0-9]{2,10}$/
        
        if let value = payload[SyncSettingsField.name] {
            switch value {
            case .null: settings.name = nil
            case .string(let text): settings.name = trimmed(text)
            default: rejected.append(SyncSettingsField.name)
            }
        }
        
        if let value = payload[SyncSettingsField.nameDefault] {
            switch value {
            case .null: break
            case .string(let text): if settings.name == nil { settings.name = trimmed(text) }
            default: rejected.append(SyncSettingsField.nameDefault)
            }
        }
        
        if let value = payload[SyncSettingsField.baseCurrency] {
            if let code = value.string, code.wholeMatch(of: pattern) != nil {
                settings.base = code
            } else {
                rejected.append(SyncSettingsField.baseCurrency)
            }
        }
        
        if let value = payload[SyncSettingsField.entryCurrency] {
            if value == .null {
                settings.entry = nil
            } else if let code = value.string, code.wholeMatch(of: pattern) != nil {
                settings.entry = code
            } else {
                rejected.append(SyncSettingsField.entryCurrency)
            }
        }
        
        if let value = payload[SyncSettingsField.data] {
            if let object = value.object {
                for (key, item) in object {
                    switch (key, item) {
                    case ("terms_accepted_at", .string):
                        if settings.data[key] == nil { settings.data[key] = item }
                    case ("terms_accepted_at", _):
                        break
                    case (_, .null):
                        settings.data[key] = nil
                    case (_, .string), (_, .int), (_, .double), (_, .bool):
                        settings.data[key] = item
                    default:
                        rejected.append(SyncSettingsField.dataPrefix + key)
                    }
                }
            } else {
                rejected.append(SyncSettingsField.data)
            }
        }
        
        if let value = payload[SyncSettingsField.categories] {
            let previous = settings.categories
            
            for (key, item) in value.object ?? [:] {
                let id = key.lowercased()
                guard UUID(uuidString: id) != nil, let fields = item.object else {
                    rejected.append(SyncSettingsField.categories + "." + key)
                    continue
                }
                
                if settings.categories[id] == deletedMark {
                    continue
                } else if item == deletedMark {
                    settings.categories[id] = deletedMark
                } else {
                    var merged = settings.categories[id]?.object ?? [:]
                    for (field, fieldValue) in fields where field != "deleted" {
                        merged[field] = fieldValue == .null ? nil : fieldValue
                    }
                    settings.categories[id] = .object(merged)
                }
            }
            
            if value.object == nil || ((try? JSONEncoder().encode(settings.categories).count) ?? 0) > categoryLimit {
                settings.categories = previous
                rejected.append(SyncSettingsField.categories)
            }
        }
        
        if settingsRow != before {
            settings.version += 1
        }
        
        return rejected
    }
    
    private func trimmed(_ text: String) -> String? {
        let value = String(text.trimmingCharacters(in: .whitespaces).unicodeScalars.prefix(50).map(Character.init))
        return value.isEmpty ? nil : value
    }
    
    private func apply(_ change: SyncChange, index: Int) -> SyncResult {
        guard entities.contains(change.entity) else {
            return SyncResult(index: index, status: .invalid, seq: nil, payload: nil, stamps: nil, deleted: nil)
        }
        
        let key = change.key
        let existing = records[key]
        let status: SyncResultStatus
        
        switch change.kind {
        case .delete:
            if let existing, existing.deleted || change.stamp <= existing.born {
                status = .stale
            } else {
                var record = existing ?? Record()
                record.deleted = true
                record.deletedStamp = change.stamp
                record.payload = [:]
                record.stamps = [:]
                record.seq = next()
                records[key] = record
                status = .applied
                
                if change.entity == "incomePlan" {
                    detachReceipts(of: change.id, stamp: change.stamp)
                }
            }
        case .patch where existing == nil:
            status = .missing
        case _ where existing?.deleted == true && (change.kind == .patch || change.stamp <= (existing?.deletedStamp ?? 0)):
            status = .deleted
        default:
            let isLive = existing.map { !$0.deleted } ?? false
            var record = isLive ? existing ?? Record() : Record()
            var taken = 0
            let fields = change.fields ?? [:]
            
            for (field, value) in fields {
                let stamp = change.stamps?[field] ?? change.stamp
                guard stamp > (record.stamps[field] ?? 0) else { continue }
                record.payload[field] = value == .null ? nil : value
                record.stamps[field] = stamp
                taken += 1
            }
            
            let isCreation = change.kind == .insert && !isLive
            if taken == 0, !isCreation {
                status = .stale
            } else {
                let isDetached = change.entity == "spend" && detachFromDeletedPlan(&record)
                record.deleted = false
                record.deletedStamp = nil
                record.born = max(existing?.born ?? 0, change.kind == .insert ? change.stamp : 0)
                record.seq = next()
                records[key] = record
                status = taken == fields.count && !isDetached ? .applied : .partial
            }
        }
        
        let current = records[key]
        let returnsRow = status != .applied && status != .missing && status != .invalid
        return SyncResult(
            index: index,
            status: status,
            seq: current?.seq,
            payload: returnsRow ? current?.payload : nil,
            stamps: returnsRow ? current?.stamps : nil,
            deleted: current?.deleted
        )
    }
    
    private func detachFromDeletedPlan(_ record: inout Record) -> Bool {
        guard
            let text = record.payload["planned"]?.object?["plan"]?.string,
            let plan = UUID(uuidString: text),
            let planRecord = records[SyncKey(type: "incomePlan", id: plan)],
            planRecord.deleted
        else { return false }
        
        record.payload["planned"] = .object(["plan": .null, "planDay": .null, "planAmount": .null])
        record.stamps["planned"] = max(record.stamps["planned"] ?? 0, planRecord.deletedStamp ?? 0, 1)
        return true
    }
    
    private func detachReceipts(of plan: UUID, stamp: Int64) {
        let planID = plan.uuidString.lowercased()
        
        for (key, record) in records where key.type == "spend" && !record.deleted {
            guard record.payload["planned"]?.object?["plan"]?.string == planID else { continue }
            var detached = record
            detached.payload["planned"] = .object(["plan": .null, "planDay": .null, "planAmount": .null])
            detached.stamps["planned"] = max(stamp, record.stamps["planned"] ?? 0)
            detached.seq = next()
            records[key] = detached
        }
    }
    
    private func next() -> Int64 {
        seq += 1
        return seq
    }
}
