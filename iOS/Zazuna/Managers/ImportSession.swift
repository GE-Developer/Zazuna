//
//  ImportSession.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class ImportSession {
    enum Phase: Equatable {
        case basket
        case reading
        case review
        case saved(ImportRecord)
    }
    
    enum PartState: Equatable {
        case waiting
        case reading
        case done
        case failed(AIFailureCode)
    }
    
    var isShowingConfirm = false
    var saveError: String?
    
    var totalPages: Int {
        files.reduce(0) { $0 + (filePages[$1.id] ?? 0) }
    }
    
    var isLocked: Bool {
        phase != .basket || runner.isReading || isPlanning
    }
    
    var isPreparing: Bool {
        !readings.isEmpty
    }
    
    var isPlanning: Bool {
        planning != nil
    }
    
    var canStart: Bool {
        phase == .basket && !files.isEmpty && !isPreparing && !isLocked && totalPages <= pageCeiling && files.count <= maxFiles
    }
    
    var readPages: Int {
        parts.filter { states[$0.id] == .done }.reduce(0) { $0 + $1.pages }
    }
    
    var readingPages: Int {
        parts.reduce(0) { $0 + $1.pages }
    }
    
    var failedParts: [ImportPart] {
        parts.filter { if case .failed = states[$0.id] { true } else { false } }
    }
    
    var foundRows: Int {
        answers.values.reduce(0) { $0 + $1.transactions.count + $1.subscriptions.count }
    }
    
    var droppedRows: Int {
        answers.values.reduce(0) { $0 + $1.dropped }
    }
    
    private(set) var phase = Phase.basket
    private(set) var files: [ImportFile] = []
    private(set) var rejected: [ImportRejectedFile] = []
    private(set) var parts: [ImportPart] = []
    private(set) var states: [UUID: PartState] = [:]
    private(set) var drafts: [ImportDraft] = [] {
        didSet { draftsRevision = UUID() }
    }
    
    private(set) var draftsRevision = UUID()
    private(set) var likeThisCounts: [String: Int] = [:]
    private(set) var totalsChecks: [ImportTotalsCheck.Result] = []
    private(set) var isSaving = false
    private(set) var isStopped = false
    
    private var filePages: [UUID: Int] = [:]
    private var verdicts: [UUID: ImportProbeFile] = [:]
    private var answers: [UUID: ImportPartAnswer] = [:]
    private var printedTotals: [(file: Int, total: ImportPartTotal)] = []
    private var statementCurrencies: [Int: String] = [:]
    private var probeCallID: String?
    private var probeFiles: [ImportFile] = []
    private var lastProbe: (signature: String, callID: String, date: Date)?
    private var context: (context: AIContext, categories: [Int: AICategoryRef])?
    private var isConfirmed = false
    private var hasAlerted = false
    private var planning: Task<Void, Never>?
    private var queue: Task<Void, Never>?
    private var readings: [UUID: Task<Void, Never>] = [:]
    
    let runner = AIRunner<ImportProbeAnswer>(task: .importProbe, policy: .importProbe)
    let maxFiles = 10
    let pageCeiling = 200
    let confirmPages = 50
    
    private let ai = AIManager.shared
    private let currencies = CurrencyManager.shared
    private let history = ImportHistoryStore.shared
    private let background = BackgroundTaskManager.shared
    private let spendStore = SpendStore.shared
    private let incomeStore = SpendStore.incomes
    private let paymentStore = PaymentStore.shared
    private let balanceStore = BalanceStore.shared
    private let saver = ImportSaver()
    private let reader = ImportPartReader()
    private let maxConcurrent = 3
    private let probeReuseWindow: TimeInterval = 9 * 60
    private let backgroundName = "Zazuna.import"
    private let accountCodes: Set<AIFailureCode> = [.budget, .noParent, .aiOff, .aiUnavailable, .noPlan, .unauthorized, .updateRequired]
    
    init() {
        runner.onResult = { [weak self] answer in
            self?.probed(answer)
        }
    }
}

// MARK: - Basket
extension ImportSession {
    func add(urls: [URL]) {
        guard !isLocked else { return }
        let picked = Array(urls.prefix(max(maxFiles - files.count, 0)))
        guard !picked.isEmpty else { return }
        let titleFormat = L10n("Import.screenshots")
        
        prepare {
            await OffMain.run { ImportFileReader().files(at: picked, titleFormat: titleFormat) }
        }
    }
    
    func add(photos: [@MainActor () async -> Data?]) {
        guard !isLocked, !photos.isEmpty, files.count < maxFiles else { return }
        let titleFormat = L10n("Import.screenshots")
        
        prepare {
            var loaded: [Data?] = []
            for load in photos where !Task.isCancelled {
                loaded.append(await load())
            }
            return await OffMain.run { [loaded] in
                ImportFileReader().screenshots(loaded, titleFormat: titleFormat)
            }
        }
    }
    
    func cancelPreparing() {
        readings.values.forEach { $0.cancel() }
        readings = [:]
    }
    
    func remove(_ file: ImportFile) {
        guard !isLocked else { return }
        files.removeAll { $0.id == file.id }
        filePages[file.id] = nil
        verdicts = [:]
    }
    
    func dismissRejected(_ file: ImportRejectedFile) {
        rejected.removeAll { $0.id == file.id }
    }
    
    func pages(of file: ImportFile) -> Int {
        filePages[file.id] ?? 0
    }
    
    func verdict(of file: ImportFile) -> ImportProbeFile? {
        verdicts[file.id]
    }
    
    private func prepare(_ read: @escaping @MainActor () async -> [ImportFileReader.Outcome]) {
        let id = UUID()
        readings[id] = Task {
            let outcomes = await read()
            readings[id] = nil
            guard !Task.isCancelled else { return }
            accept(outcomes)
        }
    }
    
    private func accept(_ outcomes: [ImportFileReader.Outcome]) {
        guard !isLocked else { return }
        for outcome in outcomes {
            switch outcome {
            case .success(let prepared):
                guard files.count < maxFiles, !files.contains(where: { $0.hash == prepared.file.hash }) else { continue }
                files.append(prepared.file)
                filePages[prepared.file.id] = prepared.pages
            case .failure(let rejection):
                rejected.append(rejection)
            }
        }
        verdicts = [:]
    }
}

// MARK: - Check
extension ImportSession {
    func start() {
        guard canStart else { return }
        if totalPages > confirmPages, !isConfirmed {
            isShowingConfirm = true
            return
        }
        guard runner.canStart(afterConsent: { [weak self] in self?.start() }) else { return }
        
        let built = ai.importContext()
        context = built
        verdicts = [:]
        hasAlerted = false
        let files = files
        probeFiles = files
        let total = totalPages
        let pages = min(pageCeiling, total + max(2, total / 4))
        let masker = ImportMasker()
        let refs = files.enumerated().map { index, file in
            AIFileRef(i: index, name: String(masker.mask(file.name).prefix(Metrics.nameLimit)), kind: file.kind.rawValue, pages: max(filePages[file.id] ?? 1, 1))
        }
        let signature = files.map(\.hash).joined(separator: ",") + "|\(pages)"
        let now = AppDependencies.now
        let callID: String
        if let last = lastProbe, last.signature == signature, now.timeIntervalSince(last.date) < probeReuseWindow {
            callID = last.callID
        } else {
            callID = UUID().uuidString.lowercased()
            lastProbe = (signature, callID, now)
        }
        let context = AIContext(language: built.context.language, today: built.context.today, categories: [], files: refs)
        
        runner.start { [weak self] run in
            guard let self else { return }
            let excerpt = await Self.excerpt(of: files)
            let request = AIRequest(
                v: AIClient.protocolVersion,
                task: AITask.importProbe.rawValue,
                callID: callID,
                pages: pages,
                context: context,
                input: AIInput(images: excerpt.images.isEmpty ? nil : excerpt.images, text: excerpt.text)
            )
            await runner.send(request, run: run)
        }
    }
    
    func confirm() {
        isConfirmed = true
        start()
    }
    
    private func probed(_ answer: ImportProbeAnswer) {
        guard let parent = runner.answeredCallID else { return }
        probeCallID = parent
        lastProbe?.callID = parent
        let files = probeFiles
        var found: [UUID: ImportProbeFile] = [:]
        for item in answer.files where files.indices.contains(item.file) {
            found[files[item.file].id] = item
        }
        verdicts = found
        
        let readable = files.indices.filter { found[files[$0].id]?.hasMovements == true }
        guard !readable.isEmpty else {
            lastProbe = nil
            return
        }
        
        planning = Task {
            let planned = await Self.plan(files, readable: readable)
            guard !Task.isCancelled else { return }
            planning = nil
            lastProbe = nil
            parts = planned
            states = Dictionary(uniqueKeysWithValues: planned.map { ($0.id, PartState.waiting) })
            answers = [:]
            isStopped = false
            phase = .reading
            readParts()
        }
    }
    
    nonisolated private static func excerpt(of files: [ImportFile]) async -> (text: String, images: [AIImage]) {
        await OffMain.run {
            let excerpt = ImportPlanner().excerpt(of: files)
            let images = excerpt.images.compactMap { ImportPartRequest.image($0.image, of: files[$0.file]) }
            return (excerpt.text, images)
        }
    }
    
    nonisolated private static func plan(_ files: [ImportFile], readable: [Int]) async -> [ImportPart] {
        await OffMain.run {
            let planner = ImportPlanner()
            return readable.flatMap { planner.parts(of: files[$0], index: $0) }
        }
    }
}

// MARK: - Reading parts
extension ImportSession {
    func stopReading() {
        guard phase == .reading else { return }
        isStopped = true
        queue?.cancel()
    }
    
    func retry(_ part: ImportPart) {
        guard phase == .review, case .failed = states[part.id], hasConsent(then: { $0.retry(part) }) else { return }
        states[part.id] = .waiting
        isStopped = false
        hasAlerted = false
        phase = .reading
        readParts()
    }
    
    func retryAll() {
        guard phase == .review, !failedParts.isEmpty, hasConsent(then: { $0.retryAll() }) else { return }
        for part in failedParts {
            states[part.id] = .waiting
        }
        isStopped = false
        hasAlerted = false
        phase = .reading
        readParts()
    }
    
    func stop() {
        cancelPreparing()
        cancelPlanning()
        queue?.cancel()
        runner.cancel()
    }
    
    private func hasConsent(then action: @escaping @MainActor (ImportSession) -> Void) -> Bool {
        guard ai.availability(for: AITask.importPart.rawValue) == .needsConsent else { return true }
        askForConsent(then: action)
        return false
    }
    
    private func askForConsent(then action: @escaping @MainActor (ImportSession) -> Void) {
        runner.consent.ask { [weak self] in
            guard let self else { return }
            action(self)
        }
    }
    
    private func cancelPlanning() {
        planning?.cancel()
        planning = nil
    }
    
    private func readParts() {
        guard queue == nil else { return }
        queue = Task { [weak self] in
            await self?.runQueue()
        }
    }
    
    private func runQueue() async {
        background.hold(backgroundName)
        defer { background.release(backgroundName) }
        
        let waiting = parts.filter { states[$0.id] == .waiting }
        await withTaskGroup(of: Void.self) { group in
            var iterator = waiting.makeIterator()
            for _ in 0..<maxConcurrent {
                guard let part = iterator.next() else { break }
                group.addTask { await self.read(part) }
            }
            while await group.next() != nil {
                guard !isStopped, !Task.isCancelled, let part = iterator.next() else { continue }
                group.addTask { await self.read(part) }
            }
        }
        
        for part in parts where states[part.id] == .waiting || states[part.id] == .reading {
            states[part.id] = .failed(.cancelled)
        }
        queue = nil
        await buildReview()
        
        if states.values.contains(.failed(.consentRequired)), !Task.isCancelled {
            askForConsent { $0.retryAll() }
        }
    }
    
    private func read(_ part: ImportPart) async {
        guard let parent = probeCallID, let context, !isStopped, !Task.isCancelled, probeFiles.indices.contains(part.file) else { return }
        states[part.id] = .reading
        
        let file = probeFiles[part.file]
        let request = ImportPartRequest(
            part: part,
            file: file,
            parent: parent,
            statement: verdicts[file.id]?.statement ?? AIStatement(),
            context: context.context
        )
        
        do {
            answers[part.id] = try await reader.read(request)
            states[part.id] = .done
        } catch {
            states[part.id] = .failed(error.code)
            if error.code == .consentRequired {
                isStopped = true
            } else if accountCodes.contains(error.code) {
                isStopped = true
                showAlert(for: error)
            } else if error.code == .offline {
                showAlert(for: error)
            }
        }
    }
    
    private func showAlert(for failure: AIFailure) {
        guard !hasAlerted else { return }
        hasAlerted = true
        switch failure.code {
        case .budget:
            runner.alert = AIAlert(title: L10n("AI.resting.title"), message: L10n("Import.stopped.budget"), action: .none, feedback: .warning)
        case .offline:
            runner.alert = AIAlert(title: L10n("AI.failed.title"), message: L10n("Paywall.error.network"), action: .none)
        case .noPlan:
            runner.openPaywall()
        case .updateRequired:
            runner.alert = AIAlert(title: L10n("Sync.Update.title"), message: L10n("AI.update.message"), action: .update)
        case .noParent:
            runner.alert = AIAlert(title: L10n("AI.failed.title"), message: L10n("AI.failed.message"), action: .none)
        default:
            runner.alert = AIAlert(title: L10n("AI.unavailable.title"), message: L10n("AI.unavailable.message"), action: .none)
        }
    }
}

// MARK: - Review
extension ImportSession {
    func setIncluded(_ isIncluded: Bool, for id: UUID) {
        guard let index = drafts.firstIndex(where: { $0.id == id }) else { return }
        drafts[index].isIncluded = isIncluded
    }
    
    func setIncluded(_ isIncluded: Bool, where match: (ImportDraft) -> Bool) {
        update(where: match) { $0.isIncluded = isIncluded }
    }
    
    func setCategory(_ id: UUID?, for draftID: UUID, likeThis: Bool) {
        guard let draft = drafts.first(where: { $0.id == draftID }), draft.spend != nil else { return }
        let key = likeThis ? ImportReviewBuilder.likeThisKey(of: draft) : nil
        update { $0.id == draftID || (key != nil && ImportReviewBuilder.likeThisKey(of: $0) == key) } change: {
            $0.spend?.categoryID = id
            $0.marks.remove(.category)
        }
    }
    
    func likeThisCount(_ draft: ImportDraft) -> Int {
        ImportReviewBuilder.likeThisKey(of: draft).flatMap { likeThisCounts[$0] } ?? 0
    }
    
    func setCurrency(_ code: String, forFile file: Int) {
        update { $0.file == file && $0.marks.contains(.currency) } change: {
            $0.spend?.currencyCode = code
            $0.payment?.currencyCode = code
            $0.marks.remove(.currency)
        }
        statementCurrencies[file] = code
        refreshTotals()
    }
    
    func markSavedSeparately(_ id: UUID) {
        guard let index = drafts.firstIndex(where: { $0.id == id }) else { return }
        drafts[index].isIncluded = false
        drafts[index].exclusion = .inApp(nil)
    }
    
    func canOpen(_ draft: ImportDraft) -> Bool {
        if let spend = draft.spend {
            return spendStore.spend(id: spend.id) == nil && incomeStore.spend(id: spend.id) == nil
        }
        if let payment = draft.payment {
            return paymentStore.payment(id: payment.id) == nil
        }
        return false
    }
    
    private func update(where match: (ImportDraft) -> Bool, change: (inout ImportDraft) -> Void) {
        var updated = drafts
        for index in updated.indices where match(updated[index]) {
            change(&updated[index])
        }
        drafts = updated
    }
    
    private func buildReview() async {
        guard let context else { return }
        let input = parts.compactMap { part in answers[part.id].map { (part: part, answer: $0) } }
        let files = probeFiles
        let sources = Dictionary(uniqueKeysWithValues: files.indices.map { index in
            (index, ImportReviewBuilder.Source(index: index, hash: files[index].hash, statement: verdicts[files[index].id]?.statement ?? AIStatement()))
        })
        let stored: [Spend]
        do {
            async let spends = spendStore.load()
            async let incomes = incomeStore.load()
            stored = try await spends + incomes
        } catch {
            Log.imports.failure("Review not built", error)
            runner.alert = AIAlert(title: L10n("AI.failed.title"), message: L10n("AI.failed.message"), action: .none)
            phase = drafts.isEmpty ? .basket : .review
            return
        }
        let existing = ImportReviewBuilder.Existing(
            spends: stored,
            payments: paymentStore.payments,
            keptIDs: Set(balanceStore.shifts.map(\.item))
        )
        let builder = ImportReviewBuilder(
            calendar: .zazuna,
            knownCodes: Set(currencies.codes),
            entryCode: currencies.entryCode,
            categories: context.categories,
            today: AppDependencies.now
        )
        printedTotals = input.flatMap { pair in pair.answer.totals.map { (file: pair.part.file, total: $0) } }
        statementCurrencies = sources.mapValues(\.statement.currency).merging(statementCurrencies) { _, chosen in chosen }
        let built = await OffMain.run {
            builder.drafts(parts: input, sources: sources, existing: existing)
        }
        
        drafts = ImportReviewBuilder.merged(built, with: drafts)
        likeThisCounts = ImportReviewBuilder.likeThisCounts(of: drafts)
        refreshTotals()
        phase = .review
    }
    
    private func refreshTotals() {
        let screenshots = probeFiles.indices.filter { probeFiles[$0].kind == .images }
        let unread = parts.filter { states[$0.id] != .done }.map(\.file)
        let waitingForCurrency = drafts.filter { $0.marks.contains(.currency) }.map(\.file)
        totalsChecks = ImportTotalsCheck().check(
            drafts: drafts,
            totals: printedTotals,
            statementCurrencies: statementCurrencies,
            knownCodes: Set(currencies.codes),
            skippedFiles: Set(screenshots + unread + waitingForCurrency)
        )
    }
}

// MARK: - Saving
extension ImportSession {
    func save() async {
        guard phase == .review, !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        
        do {
            let record = try await saver.save(drafts.filter(\.isIncluded), files: probeFiles.map(\.name))
            phase = .saved(record)
        } catch is CancellationError {
            return
        } catch {
            saveError = L10n("Import.saveFailed")
        }
    }
    
    func undo(_ record: ImportRecord) async -> Bool {
        do {
            return try await history.undo(record)
        } catch is CancellationError {
            return false
        } catch {
            Log.imports.failure("Import not undone", error)
            saveError = L10n("Import.undoFailed")
            return false
        }
    }
}
