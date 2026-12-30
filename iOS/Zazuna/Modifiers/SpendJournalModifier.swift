//
//  SpendJournalModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SpendJournalModifier: ViewModifier {
    @Bindable var journal: SpendJournalViewModel
    
    let query: String
    
    func body(content: Content) -> some View {
        content
            .actionAlerts(journal.actions)
            .spendDetails(journal.actions)
            .closableSheet(isPresented: $journal.isShowingMonths, closeTitle: journal.titles.close) { JournalMonthsView(vm: journal) }
            .onChange(of: journal.saveCount) { withTransaction(Transaction(animation: nil)) { journal.showLastSaved() } }
            .onChange(of: journal.lastAddedSpend) { journal.revealLastAdded() }
            .task(id: journal.searchKey(for: query)) { await journal.search(query) }
    }
}
