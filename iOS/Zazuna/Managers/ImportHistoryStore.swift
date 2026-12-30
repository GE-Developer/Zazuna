//
//  ImportHistoryStore.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class ImportHistoryStore {
    @ObservationIgnored private(set) var generation = 0
    @ObservationIgnored private var loading: Task<Void, Never>?
    
    private(set) var records: [ImportRecord] = []
    private(set) var isUndoing = false
    
    private let url: URL?
    private let limit = 20
    
    init(url: URL? = URL.applicationSupportDirectory.appending(path: "Imports.json")) {
        self.url = url
    }
    
    func load() {
        guard loading == nil, let url else { return }
        let generation = generation
        
        loading = Task {
            let stored = await StorageQueue.value {
                (try? Data(contentsOf: url)).flatMap { data in
                    Log.imports.attempt("History not read") { try JSONDecoder().decode([ImportRecord].self, from: data) }
                } ?? []
            }
            guard generation == self.generation else { return }
            records = stored
        }
    }
    
    func add(_ record: ImportRecord, from generation: Int) async {
        load()
        await loading?.value
        guard generation == self.generation else { return }
        
        records.insert(record, at: 0)
        records = Array(records.prefix(limit))
        persist()
    }
    
    @discardableResult
    func undo(_ record: ImportRecord) async throws -> Bool {
        guard !isUndoing else { return false }
        isUndoing = true
        let generation = generation
        var rest = record
        
        defer {
            isUndoing = false
            if generation == self.generation {
                keep(rest)
            }
        }
        
        try await BalanceKeeper().delete(
            spendIDs: record.spendIDs,
            incomeIDs: record.incomeIDs,
            paymentIDs: record.paymentIDs,
            now: AppDependencies.now
        ) { rest.remove($0) }
        return true
    }
    
    func forget() {
        generation += 1
        loading = nil
        records = []
    }
    
    func reset() {
        forget()
        persist()
    }
    
    private func keep(_ rest: ImportRecord) {
        if rest.count == 0 {
            records.removeAll { $0.id == rest.id }
        } else if let index = records.firstIndex(where: { $0.id == rest.id }) {
            records[index] = rest
        }
        persist()
    }
    
    private func persist() {
        guard let url else { return }
        let records = records
        
        StorageQueue.run {
            Log.imports.attempt("History not saved") {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try JSONEncoder().encode(records).write(to: url, options: [.atomic, .completeFileProtection])
            }
        }
    }
}

// MARK: - Shared
extension ImportHistoryStore {
    static var shared: ImportHistoryStore {
        AppDependencies.scoped?.importHistory ?? live
    }
    
    private static let live = ImportHistoryStore()
}
