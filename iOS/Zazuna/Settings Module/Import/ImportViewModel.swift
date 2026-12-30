//
//  ImportViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import UniformTypeIdentifiers

@MainActor
@Observable
final class ImportViewModel {
    struct TotalsLine: Identifiable {
        let id: String
        let text: String
        let isMatch: Bool
    }
    
    struct NothingFile: Identifiable {
        let id: UUID
        let name: String
        let reason: String
    }
    
    struct CurrencyFile: Identifiable {
        let id: Int
        let title: String
    }
    
    var isShowingFiles = false
    var isShowingPhotos = false
    var isShowingDelete = false
    var recordToDelete: ImportRecord?
    var openDraft: ImportDraft?
    
    var isShowingError: Bool {
        get { session.saveError != nil }
        set { if !newValue { session.saveError = nil } }
    }
    
    var session: ImportSession {
        manager.session
    }
    
    var history: [ImportRecord] {
        historyStore.records
    }
    
    var hasChanges: Bool {
        session.isSaving
    }
    
    var isDeleting: Bool {
        historyStore.isUndoing
    }
    
    var isUnavailable: Bool {
        session.runner.availability == .hidden
    }
    
    var canAddFiles: Bool {
        !session.isLocked && !session.isPreparing && session.files.count < session.maxFiles
    }
    
    var isNothingToRead: Bool {
        !session.files.isEmpty && session.files.allSatisfy { isNothing($0) }
    }
    
    var basketHint: String? {
        if isUnavailable {
            return L10n("Import.unavailable")
        }
        guard !session.files.isEmpty else { return nil }
        var lines = [pagesSummary]
        if session.files.count > session.maxFiles {
            lines.append(L10n("Import.tooManyFiles"))
        }
        if session.totalPages > session.pageCeiling {
            lines.append(L10n("Import.tooManyPages"))
        }
        if let footer = session.runner.footer {
            lines.append(footer)
        }
        return lines.joined(separator: "\n")
    }
    
    var confirmTitle: String {
        String(format: L10n("Import.confirm.title"), session.totalPages)
    }
    
    var confirmMessage: String {
        String(format: L10n("Import.confirm.message"), minutes)
    }
    
    var readingTitle: String {
        String(format: L10n("Import.reading"), session.readPages, session.readingPages)
    }
    
    var foundTitle: String? {
        session.foundRows > 0 ? L10n("\(session.foundRows) Import.found") : nil
    }
    
    var readingProgress: Double {
        guard session.readingPages > 0 else { return 0 }
        return min(Double(session.readPages) / Double(session.readingPages), 1)
    }
    
    var review: ImportReviewSummary {
        let key: [AnyHashable] = [session.draftsRevision, currency.baseCode, language.locale]
        
        return reviewCache.value(for: key) {
            ImportReviewSummary(drafts: session.drafts, money: Formatters.current.money)
        }
    }
    
    var canSave: Bool {
        !session.isSaving && review.includedCount > 0
    }
    
    var addTitle: String {
        String(format: L10n("Import.addCount"), review.includedCount)
    }
    
    var totalsLines: [TotalsLine] {
        let checks = session.totalsChecks
        let hasSeveralFiles = Set(checks.map(\.file)).count > 1
        return checks.map { result in
            let fileName = file(at: result.file)?.name ?? ""
            let hasSeveralCurrencies = checks.filter { $0.file == result.file }.count > 1
            let name = [hasSeveralFiles ? fileName : "", hasSeveralCurrencies ? result.currency : ""]
                .filter { !$0.isEmpty }
                .joined(separator: ", ")
            let text = result.isMatch
                ? L10n("Import.totals.match")
                : result.gaps.map { gapText($0, currency: result.currency) }.joined(separator: "\n")
            return TotalsLine(id: result.id, text: name.isEmpty ? text : name + "\n" + text, isMatch: result.isMatch)
        }
    }
    
    var totalsHint: String? {
        session.totalsChecks.contains { !$0.isMatch } ? L10n("Import.totals.hint") : nil
    }
    
    var droppedText: String? {
        session.droppedRows > 0 ? L10n("\(session.droppedRows) Import.dropped") : nil
    }
    
    var nothingFiles: [NothingFile] {
        session.files.compactMap { file in
            nothingReason(of: file).map { NothingFile(id: file.id, name: file.name, reason: $0) }
        }
    }
    
    var filesNeedingCurrency: [CurrencyFile] {
        review.filesNeedingCurrency.compactMap { index in
            file(at: index).map { CurrencyFile(id: index, title: String(format: L10n("Import.currency"), $0.name)) }
        }
    }
    
    private var pagesSummary: String {
        L10n("\(session.totalPages) Import.pages") + "\n" + L10n("\(minutes) Import.minutes")
    }
    
    private var minutes: Int {
        max(1, Int((Double(session.totalPages) / 12).rounded(.up)))
    }
    
    let title = L10n("Import.title")
    let introText = L10n("Import.hint")
    let chooseFilesTitle = L10n("Import.chooseFiles")
    let chooseScreenshotsTitle = L10n("Import.chooseScreenshots")
    let preparingTitle = L10n("Import.preparing")
    let removeTitle = L10n("Import.remove")
    let startTitle = L10n("Import.start")
    let confirmAction = L10n("Import.confirm.action")
    let stopTitle = L10n("Import.stop")
    let readingHint = L10n("Import.reading.hint")
    let retryTitle = L10n("Import.retry")
    let retryAllTitle = L10n("Import.retryAll")
    let nothingTitle = L10n("AI.none.title")
    let currencyHint = L10n("AI.check.currency")
    let expensesTitle = L10n("Import.expenses")
    let incomesTitle = L10n("Import.incomes")
    let subscriptionsTitle = L10n("Import.subscriptions")
    let notAddedTitle = L10n("Import.notAdded")
    let addAllTitle = L10n("Import.addAll")
    let skipAllTitle = L10n("Import.skipAll")
    let addOneTitle = L10n("Import.addOne")
    let skipTitle = L10n("Import.skipOne")
    let addedText = L10n("Import.added")
    let skippedText = L10n("Import.skipped")
    let historyTitle = L10n("Import.history")
    let deleteTitle = L10n("Import.delete.title")
    let deleteAction = L10n("Import.delete")
    let errorTitle = L10n("Payments.Error.save")
    let titles = CommonTitles()
    let maxPhotos = 30
    let fileTypes: [UTType] = [.commaSeparatedText, .tabSeparatedText, .pdf, .image, .plainText, .json, .xml]
        + ["xlsx", "xls", "ofx", "qif", "numbers"].compactMap { UTType(filenameExtension: $0) }
    
    private let manager = ImportManager.shared
    private let historyStore = ImportHistoryStore.shared
    private let categoryStore = CategoryStore.shared
    private let currency = CurrencyManager.shared
    private let paymentStore = PaymentStore.shared
    private let language = LanguageManager.shared
    private let haptics = HapticsManager.shared
    private let reviewCache = KeyedCache<ImportReviewSummary>()
    
    // MARK: - Basket
    
    func filesPicked(_ result: Result<[URL], any Error>) {
        guard case .success(let urls) = result else { return }
        session.add(urls: urls)
    }
    
    func photosPicked(_ photos: [@MainActor () async -> Data?]) {
        session.add(photos: photos)
    }
    
    func remove(_ file: ImportFile) {
        session.remove(file)
        haptics.play(.light)
    }
    
    func subtitle(of file: ImportFile) -> String {
        nothingReason(of: file) ?? L10n("\(session.pages(of: file)) Import.pages")
    }
    
    func isNothing(_ file: ImportFile) -> Bool {
        nothingReason(of: file) != nil
    }
    
    func message(of error: ImportFileError) -> String {
        switch error {
        case .locked: L10n("Import.error.locked")
        case .unreadable: L10n("Import.error.unreadable")
        case .empty: L10n("Import.error.empty")
        case .tooLarge: L10n("Import.error.tooLarge")
        case .unsupported: L10n("Import.error.unsupported")
        }
    }
    
    // MARK: - Reading
    
    func reviewReady() {
        let partsFailed = !session.failedParts.isEmpty && !session.isStopped
        haptics.play(partsFailed ? .warning : .success)
    }
    
    func nothingFound() {
        haptics.play(.warning)
    }
    
    func failedTitle(_ part: ImportPart) -> String {
        let source = file(at: part.file)
        let key: String.LocalizationValue = switch source?.kind ?? .text {
        case .pdf: "Import.failed.pages"
        case .table: "Import.failed.rows"
        case .images: "Import.failed.screenshots"
        case .text: "Import.failed.lines"
        }
        return (source?.name ?? "") + "\n" + String(format: L10n(key), part.span.lowerBound, part.span.upperBound)
    }
    
    // MARK: - Review
    
    func title(of total: ImportReviewSummary.Total) -> String {
        switch total.id {
        case .expenses: expensesTitle
        case .incomes: incomesTitle
        case .subscriptions: subscriptionsTitle
        case .notAdded: notAddedTitle
        }
    }
    
    func title(of group: ImportReviewSummary.Group) -> String {
        let name = switch group.id {
        case .inApp: L10n("Import.group.inApp")
        case .cash: L10n("Import.group.cash")
        case .ownTransfer: L10n("Import.group.ownTransfer")
        case .pending: L10n("Import.group.pending")
        case .refunded: L10n("Import.group.refunded")
        case .duplicate: L10n("Import.group.duplicate")
        case .ended: L10n("Import.group.ended")
        }
        return "\(name) \(group.drafts.count)"
    }
    
    func item(for draft: ImportDraft) -> ImportRowItem {
        if let spend = draft.spend {
            let category = spend.categoryID.flatMap { id in categories(for: draft).first { $0.id == id }?.title }
            let title = spend.note.isEmpty ? (category ?? L10n("Import.noName")) : spend.note
            return item(for: draft, title: title, detail: category, amount: spend.amount, currencyCode: spend.currencyCode, day: spend.day)
        }
        
        let payment = draft.payment
        return item(
            for: draft,
            title: payment?.name ?? "",
            detail: payment?.cycle.title,
            amount: payment?.amount,
            currencyCode: payment?.currencyCode ?? "",
            day: payment?.firstBillDate
        )
    }
    
    func toggle(_ draft: ImportDraft) {
        session.setIncluded(!draft.isIncluded, for: draft.id)
        haptics.play(.selection)
    }
    
    func toggleAll(in group: ImportReviewSummary.Group) {
        let ids = Set(group.drafts.map(\.id))
        session.setIncluded(!group.isAllIncluded) { ids.contains($0.id) }
        haptics.play(.selection)
    }
    
    func open(_ draft: ImportDraft) {
        guard openDraft == nil, !session.isSaving, session.canOpen(draft) else { return }
        openDraft = draft
    }
    
    func formClosed() {
        guard let draft = session.drafts.first(where: { $0.id == openDraft?.id }) else { return }
        if let spend = draft.spend, SpendStore.store(for: spend.kind).spend(id: spend.id) != nil {
            session.markSavedSeparately(draft.id)
        } else if let payment = draft.payment, paymentStore.payment(id: payment.id) != nil {
            session.markSavedSeparately(draft.id)
        }
    }
    
    func categories(for draft: ImportDraft) -> [PaymentCategory] {
        guard let spend = draft.spend else { return [] }
        return categoryStore.categories(of: spend.kind == .income ? .income : .spending)
    }
    
    func setCategory(_ category: PaymentCategory?, for draft: ImportDraft, likeThis: Bool) {
        session.setCategory(category?.id, for: draft.id, likeThis: likeThis)
        haptics.play(.selection)
    }
    
    func likeThisTitle(_ draft: ImportDraft) -> String? {
        let count = session.likeThisCount(draft)
        return count > 1 ? String(format: L10n("Import.likeThis"), count) : nil
    }
    
    func setCurrency(_ code: String, forFile file: Int) {
        session.setCurrency(code, forFile: file)
    }
    
    // MARK: - Saving
    
    func save() {
        Task {
            await session.save()
            if case .saved = session.phase {
                haptics.play(.success)
            } else if session.saveError != nil {
                haptics.play(.error)
            }
        }
    }
    
    func savedTitle(_ record: ImportRecord) -> String {
        L10n("\(record.count) Import.saved")
    }
    
    func startOverIfSaved() {
        if case .saved = session.phase {
            manager.startOver()
        }
    }
    
    // MARK: - History
    
    func recordTitle(_ record: ImportRecord) -> String {
        DayFormatter(locale: language.locale).stringWithTime(record.date)
    }
    
    func recordSubtitle(_ record: ImportRecord) -> String {
        L10n("\(record.count) Import.records")
    }
    
    func askDelete(_ record: ImportRecord) {
        recordToDelete = record
        isShowingDelete = true
        haptics.play(.warning)
    }
    
    func deleteMessage(_ record: ImportRecord) -> String {
        L10n("\(record.count) Import.delete.message")
    }
    
    func delete(_ record: ImportRecord) {
        Task {
            guard await session.undo(record) else {
                if session.saveError != nil {
                    haptics.play(.error)
                }
                return
            }
            haptics.play(.light)
            if case .saved(let saved) = session.phase, saved.id == record.id {
                manager.startOver()
            }
        }
    }
    
    // MARK: - Helpers
    
    private func file(at index: Int) -> ImportFile? {
        session.files.indices.contains(index) ? session.files[index] : nil
    }
    
    private func nothingReason(of file: ImportFile) -> String? {
        guard let verdict = session.verdict(of: file), !verdict.hasMovements else { return nil }
        return verdict.reason.isEmpty ? L10n("Import.nothing.generic") : verdict.reason
    }
    
    private func item(for draft: ImportDraft, title: String, detail: String?, amount: Decimal?, currencyCode: String, day: Date?) -> ImportRowItem {
        let formatter = Formatters.current
        let warning = check(for: draft)
        let subtitle = warning ?? reason(for: draft) ?? detail
        let money = amount.map { formatter.money.trimmedStrings($0, code: currencyCode) }
        
        return ImportRowItem(
            id: draft.id,
            title: title,
            subtitle: subtitle,
            money: money,
            day: day.map { formatter.incomeDates.dayText($0, today: AppDependencies.now) },
            isIncluded: draft.isIncluded,
            isIncome: draft.isIncome,
            isWarning: warning != nil,
            accessibilityLabel: [title, subtitle].compactMap(\.self).joined(separator: ", "),
            accessibilityValue: [money?.full, draft.isIncluded ? addedText : skippedText].compactMap(\.self).joined(separator: ", ")
        )
    }
    
    private func check(for draft: ImportDraft) -> String? {
        let hints = AIMarkHints(marks: draft.marks)
        return hints.amount ?? hints.date ?? hints.schedule
    }
    
    private func reason(for draft: ImportDraft) -> String? {
        guard case .inApp(let name?) = draft.exclusion else { return nil }
        return String(format: L10n("Import.inApp.named"), name)
    }
    
    private func gapText(_ gap: ImportTotalsCheck.Gap, currency: String) -> String {
        let amount = Formatters.current.money.trimmedStrings(abs(gap.difference), code: currency).full
        let key: String.LocalizationValue = switch gap.kind {
        case .moneyOut: gap.difference > 0 ? "Import.totals.outLess" : "Import.totals.outMore"
        case .moneyIn: gap.difference > 0 ? "Import.totals.inLess" : "Import.totals.inMore"
        case .balance: "Import.totals.balance"
        }
        return String(format: L10n(key), amount)
    }
}
