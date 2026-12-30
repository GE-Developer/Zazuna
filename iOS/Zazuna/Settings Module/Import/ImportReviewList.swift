//
//  ImportReviewList.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ImportReviewList: View {
    let vm: ImportViewModel
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension ImportReviewList {
    private var content: some View {
        List {
            summary
            
            if !vm.session.failedParts.isEmpty || vm.droppedText != nil {
                failed
            }
            
            if !vm.nothingFiles.isEmpty {
                filesWithNothing
            }
            
            if !vm.filesNeedingCurrency.isEmpty {
                missingCurrencies
            }
            
            rows(vm.review.expenses, title: vm.expensesTitle)
            rows(vm.review.incomes, title: vm.incomesTitle)
            rows(vm.review.subscriptions, title: vm.subscriptionsTitle)
            
            ForEach(vm.review.groups) { group in
                groupSection(group)
            }
        }
        .listScreenStyle()
    }
    
    private var summary: some View {
        Section {
            ForEach(vm.review.totals) { total in
                HStack(alignment: .firstTextBaseline, spacing: Metrics.iconSpacing) {
                    Text(vm.title(of: total))
                        .foregroundStyle(Color.zazuna.mainText)
                    Spacer(minLength: 0)
                    VStack(alignment: .trailing, spacing: Metrics.spaceXXS) {
                        Text(String(total.count))
                            .monospacedDigit()
                            .foregroundStyle(Color.zazuna.mainText)
                        if let amounts = total.amounts {
                            Text(amounts)
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(Color.zazuna.secondaryText)
                                .multilineTextAlignment(.trailing)
                        }
                    }
                }
                .padding(.vertical, Metrics.spaceXS)
                .accessibilityElement(children: .combine)
            }
            ForEach(vm.totalsLines) { line in
                Label {
                    Text(line.text)
                        .font(.subheadline)
                        .foregroundStyle(line.isMatch ? Color.zazuna.mainText : Color.zazuna.warning)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    (line.isMatch ? Image.system.totalsMatch : Image.system.totalsDiffer)
                        .foregroundStyle(line.isMatch ? Color.zazuna.income : Color.zazuna.warning)
                }
                .padding(.vertical, Metrics.spaceXS)
                .accessibilityElement(children: .combine)
            }
        } footer: {
            FormHint(text: vm.totalsHint)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var failed: some View {
        Section {
            ForEach(vm.session.failedParts) { part in
                HStack(spacing: Metrics.iconSpacing) {
                    Text(vm.failedTitle(part))
                        .font(.subheadline)
                        .foregroundStyle(Color.zazuna.warning)
                    Spacer(minLength: 0)
                    Button(vm.retryTitle) { vm.session.retry(part) }
                        .buttonStyle(.borderless)
                        .frame(minHeight: Metrics.hitTarget)
                        .contentShape(.rect)
                }
                .padding(.vertical, Metrics.spaceXS)
            }
            if vm.session.failedParts.count > 1 {
                Button(vm.retryAllTitle) { vm.session.retryAll() }
                    .rowHeight(.field)
            }
            if let dropped = vm.droppedText {
                Text(dropped)
                    .font(.subheadline)
                    .foregroundStyle(Color.zazuna.warning)
                    .padding(.vertical, Metrics.spaceXS)
            }
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var filesWithNothing: some View {
        Section {
            ForEach(vm.nothingFiles) { file in
                RowTitles(title: file.name, subtitle: file.reason, subtitleColor: Color.zazuna.warning)
                    .padding(.vertical, Metrics.spaceXS)
            }
        } header: {
            SectionTitle(title: vm.nothingTitle, isSecondary: true)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var missingCurrencies: some View {
        Section {
            ForEach(vm.filesNeedingCurrency) { file in
                NavigationLink {
                    NavigationLazyView(CurrencyPickerView(selection: Binding(
                        get: { nil },
                        set: { code in
                            if let code {
                                vm.setCurrency(code, forFile: file.id)
                            }
                        }
                    )))
                } label: {
                    Text(file.title)
                        .foregroundStyle(Color.zazuna.mainText)
                        .rowHeight(.field)
                }
            }
        } footer: {
            FormHint(text: vm.currencyHint)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private func rows(_ drafts: [ImportDraft], title: String) -> some View {
        if !drafts.isEmpty {
            Section {
                ForEach(drafts) { draft in
                    row(draft)
                }
            } header: {
                SectionTitle(title: title, isSecondary: true)
            }
            .listRowBackground(Color.zazuna.groupBackground)
        }
    }
    
    private func groupSection(_ group: ImportReviewSummary.Group) -> some View {
        Section {
            ForEach(group.drafts) { draft in
                row(draft)
            }
        } header: {
            groupHeader(group)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private func groupHeader(_ group: ImportReviewSummary.Group) -> some View {
        HStack {
            SectionTitle(title: vm.title(of: group), isSecondary: true)
            Spacer(minLength: 0)
            Button(group.isAllIncluded ? vm.skipAllTitle : vm.addAllTitle) { vm.toggleAll(in: group) }
                .font(.footnote)
                .buttonStyle(.borderless)
                .frame(minHeight: Metrics.hitTarget)
                .contentShape(.rect)
        }
    }
    
    private func row(_ draft: ImportDraft) -> some View {
        let item = vm.item(for: draft)
        return HStack(spacing: Metrics.spaceS) {
            Button(action: { vm.toggle(draft) }) {
                (item.isIncluded ? Image.system.selected : Image.system.unselected)
                    .font(.title3)
                    .foregroundStyle(item.isIncluded ? Color.zazuna.accent : Color.zazuna.secondaryText)
                    .frame(width: Metrics.hitTarget, height: Metrics.hitTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(.borderless)
            
            Button(action: { vm.open(draft) }) {
                HStack(spacing: Metrics.iconSpacing) {
                    RowTitles(title: item.title, subtitle: item.subtitle, subtitleColor: item.isWarning ? Color.zazuna.warning : Color.zazuna.secondaryText)
                    Spacer(minLength: 0)
                    if let money = item.money {
                        RowValue(money: money, subtitle: item.day, moneyColor: item.isIncome ? Color.zazuna.income : Color.zazuna.mainText)
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.pressableWide)
        }
        .padding(.vertical, Metrics.spaceXS)
        .opacity(item.isIncluded ? 1 : Metrics.contrastDimming)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.accessibilityLabel)
        .accessibilityValue(item.accessibilityValue)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { vm.open(draft) }
        .accessibilityAction(named: item.isIncluded ? vm.skipTitle : vm.addOneTitle) { vm.toggle(draft) }
        .contextMenu { categoryMenu(draft) }
    }
    
    @ViewBuilder
    private func categoryMenu(_ draft: ImportDraft) -> some View {
        let categories = vm.categories(for: draft)
        if !categories.isEmpty {
            ForEach(categories) { category in
                Button(category.title) { vm.setCategory(category, for: draft, likeThis: false) }
            }
            if let likeThis = vm.likeThisTitle(draft) {
                Menu(likeThis) {
                    ForEach(categories) { category in
                        Button(category.title) { vm.setCategory(category, for: draft, likeThis: true) }
                    }
                }
            }
        }
    }
}
