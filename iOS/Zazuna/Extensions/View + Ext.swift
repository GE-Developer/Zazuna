//
//  View + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension View {
    func prominentButtonStyle() -> some View {
        foregroundStyle(Color.zazuna.onAccent)
            .systemProminentButtonStyle()
    }
    
    @ViewBuilder
    private func systemProminentButtonStyle() -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            buttonStyle(.glassProminent)
        } else {
            buttonStyle(.borderedProminent)
        }
        #else
        buttonStyle(.borderedProminent)
        #endif
    }
    
    @ViewBuilder
    func floatingButtonStyle() -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            buttonStyle(.glass)
        } else {
            materialButtonStyle()
        }
        #else
        materialButtonStyle()
        #endif
    }
    
    private func materialButtonStyle() -> some View {
        buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .background(.regularMaterial, in: .capsule)
    }
    
    @ViewBuilder
    private func readableTabBar() -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            self
        } else {
            modifier(TabBarBackgroundModifier())
        }
        #else
        modifier(TabBarBackgroundModifier())
        #endif
    }
    
    @ViewBuilder
    func minimizingTabBar() -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
        #else
        self
        #endif
    }
    
    func barStyle() -> some View {
        tint(Color.zazuna.mainText)
            .readableTabBar()
    }
    
    func listScreenStyle(glow: [Color] = [], width: CGFloat = Metrics.readableWidth) -> some View {
        scrollContentBackground(.hidden)
            .scrollIndicators(.never)
            .modifier(ReadableWidthModifier(width: width))
            .background { ScreenBackground(glow: glow) }
            .tint(Color.zazuna.accent)
            .environment(\.defaultMinListRowHeight, Metrics.minRowHeight)
    }
    
    func chipShape() -> some View {
        font(.subheadline)
            .fitsOneLine()
            .padding(.horizontal, Metrics.cardInset)
            .frame(minHeight: Metrics.hitTarget)
    }
    
    func cardChipShape() -> some View {
        font(.subheadline)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, Metrics.cardInset)
            .padding(.vertical, Metrics.spaceS)
            .frame(minHeight: Metrics.hitTarget)
    }
    
    func rowHeight(_ height: RowHeight) -> some View {
        frame(minHeight: height.rawValue)
    }
    
    func rowPadding() -> some View {
        padding(.horizontal, Metrics.cardInset)
            .padding(.vertical, Metrics.rowInset)
    }
    
    func clearRow(top: CGFloat = 0, side: CGFloat = 0) -> some View {
        listRowInsets(EdgeInsets(top: top, leading: side, bottom: 0, trailing: side))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.zazuna.clear)
    }
    
    func cardSurface() -> some View {
        background(Color.zazuna.groupBackground, in: .rect(cornerRadius: surfaceRadius, style: .continuous))
    }
    
    private var surfaceRadius: CGFloat {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            return Metrics.sectionRadius
        }
        #endif
        
        return Metrics.legacySectionRadius
    }
    
    func chatSurface(_ color: Color = Color.zazuna.groupBackground) -> some View {
        background(color, in: .rect(cornerRadius: Metrics.cardRadius, style: .continuous))
    }
    
    func capsuleBackground(_ color: Color = Color.zazuna.groupBackground) -> some View {
        padding(.horizontal, Metrics.capsuleWidthInset)
            .padding(.vertical, Metrics.capsuleHeightInset)
            .background(color, in: .capsule)
    }
    
    func tapArea(width: CGFloat = 0, height: CGFloat = 0) -> some View {
        padding(.horizontal, width)
            .padding(.vertical, height)
            .contentShape(.rect)
            .padding(.horizontal, -width)
            .padding(.vertical, -height)
    }
    
    func compactTopMargin() -> some View {
        contentMargins(.top, Metrics.screenTop, for: .scrollContent)
    }
    
    func emptyState<EmptyState: View>(
        _ isEmpty: Bool,
        @ViewBuilder content: () -> EmptyState
    ) -> some View {
        modifier(EmptyStateModifier(isEmpty: isEmpty, emptyState: content()))
    }
    
    func pinnedSearch(_ search: SearchState, prompt: String) -> some View {
        let state = Bindable(search)
        return pinnedSearch(text: state.text, isPresented: state.isPresented, prompt: prompt)
    }
    
    @ViewBuilder
    private func pinnedSearch(text: Binding<String>, isPresented: Binding<Bool>, prompt: String) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            searchable(text: text, isPresented: isPresented, prompt: prompt)
        } else {
            drawerSearch(text: text, isPresented: isPresented, prompt: prompt)
        }
        #else
        drawerSearch(text: text, isPresented: isPresented, prompt: prompt)
        #endif
    }
    
    func drawerSearch(text: Binding<String>, isPresented: Binding<Bool>, prompt: String) -> some View {
        searchable(
            text: text,
            isPresented: isPresented,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: prompt
        )
    }
    
    func searchOnDemand(_ search: SearchState, prompt: String) -> some View {
        let state = Bindable(search)
        return modifier(SearchOnDemandModifier(isShown: state.isShown, text: state.text, isPresented: state.isPresented, prompt: prompt))
    }
    
    func paywall(_ reason: Binding<PaywallReason?>, onDismiss: @escaping @MainActor () -> Void = {}) -> some View {
        modifier(PaywallModifier(reason: reason, onDismiss: onDismiss))
    }
    
    func rootTitle(_ title: String) -> some View {
        modifier(RootTitleModifier(title: title))
    }
    
    func pointerHighlight(_ shape: some Shape) -> some View {
        modifier(PointerHighlightModifier(shape: shape))
    }
    
    func fixedTextSize() -> some View {
        modifier(FixedTextSizeModifier())
    }
    
    func rowOverflow(isEnabled: Bool) -> some View {
        modifier(RowOverflowModifier(isEnabled: isEnabled))
    }
    
    func theme(_ theme: AppTheme) -> some View {
        modifier(ThemeModifier(theme: theme))
    }
    
    func changeErrorAlert(_ changes: ChangeRunner) -> some View {
        modifier(ChangeErrorModifier(changes: changes))
    }
    
    func actionAlerts(_ actions: some DeletionActions) -> some View {
        deleteAlert(actions.deletion, message: { actions.deleteMessage(for: $0) }, action: { actions.delete($0) })
            .changeErrorAlert(actions.changes)
    }
    
    private func deleteAlert<Item>(
        _ request: DeleteRequest<Item>,
        message: @escaping @MainActor (Item) -> String,
        action: @escaping @MainActor (Item) -> Void
    ) -> some View {
        modifier(DeleteAlertModifier(request: request, message: message, action: action))
    }
    
    func categoriesSheet(isPresented: Binding<Bool>, kind: CategoryKind, onCreate: @escaping (UUID) -> Void) -> some View {
        modifier(CategoriesSheetModifier(isPresented: isPresented, kind: kind, onCreate: onCreate))
    }
    
    func closableSheet<Sheet: View>(isPresented: Binding<Bool>, closeTitle: String, @ViewBuilder content: @escaping () -> Sheet) -> some View {
        modifier(ClosableSheetModifier(isPresented: isPresented, closeTitle: closeTitle, sheet: content))
    }
    
    func onDayChange(perform action: @escaping @MainActor () -> Void) -> some View {
        modifier(DayChangeModifier(action: action))
    }
    
    func appSheets(isActive: Bool) -> some View {
        modifier(AppSheetsModifier(isActive: isActive))
    }
    
    func trackedSheet() -> some View {
        modifier(TrackedSheetModifier())
    }
    
    func protectsChanges(_ hasChanges: Bool) -> some View {
        modifier(UnsavedChangesModifier(hasChanges: hasChanges))
    }
    
    func adaptiveDetents() -> some View {
        modifier(AdaptiveDetentsModifier())
    }
    
    func inputForm(
        focus: FocusState<InputField?>.Binding,
        titles: CommonTitles,
        canSave: Bool,
        hasChanges: Bool,
        currency: Binding<String>? = nil,
        save: @escaping @MainActor () -> Bool,
        finish: @escaping @MainActor () -> Void
    ) -> some View {
        modifier(InputFormModifier(
            focus: focus,
            titles: titles,
            canSave: canSave,
            hasChanges: hasChanges,
            currency: currency,
            save: save,
            finish: finish
        ))
    }
    
    func linkButtonStyle(isSubtle: Bool = false) -> some View {
        buttonStyle(LinkButtonStyle(isSubtle: isSubtle))
    }
    
    func keyboardDone(_ title: String, isActive: Bool, action: @escaping () -> Void) -> some View {
        modifier(KeyboardDoneModifier(title: title, isActive: isActive, action: action))
    }
    
    func errorAlert(_ title: String, okTitle: String, message: Binding<String?>) -> some View {
        alert(title, isPresented: Binding(
            get: { message.wrappedValue != nil },
            set: { if !$0 { message.wrappedValue = nil } }
        )) {
            Button(okTitle) {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }
    
    func confirmAlert(
        _ title: String,
        isPresented: Binding<Bool>,
        actionTitle: String,
        cancelTitle: String,
        message: String? = nil,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        alert(title, isPresented: isPresented) {
            Button(actionTitle, role: .destructive, action: action)
            Button(cancelTitle, role: .cancel) {}
        } message: {
            if let message {
                Text(message)
            }
        }
    }
    
    func paymentDetails(_ actions: PaymentActions) -> some View {
        modifier(DetailModifier(item: Bindable(actions).paymentToShow) { PaymentDetailView(payment: $0) })
    }
    
    func closeWhenDeleted(_ isDeleted: Bool) -> some View {
        modifier(CloseWhenDeletedModifier(isDeleted: isDeleted))
    }
    
    func spendDetails(_ actions: SpendActions) -> some View {
        modifier(DetailModifier(item: Bindable(actions).spendToShow) { SpendDetailView(spend: $0) })
    }
    
    func spendJournal(_ journal: SpendJournalViewModel, query: String) -> some View {
        modifier(SpendJournalModifier(journal: journal, query: query))
    }
    
    func assetDetails(_ actions: AssetActions) -> some View {
        modifier(DetailModifier(item: Bindable(actions).assetToShow) { AssetDetailView(asset: $0) })
    }
    
    func entryDetails(_ actions: AssetEntryActions) -> some View {
        modifier(DetailModifier(item: Bindable(actions).entryToShow) { AssetEntryDetailView(entry: $0) })
    }
    
    func goalDetails(_ actions: GoalActions) -> some View {
        modifier(DetailModifier(item: Bindable(actions).goalToShow) { GoalDetailView(goal: $0) })
    }
    
    func balanceForm(_ draft: Binding<BalanceDraft?>) -> some View {
        modifier(BalanceFormModifier(draft: draft))
    }
    
    func debtDetails(_ actions: DebtActions) -> some View {
        modifier(DetailModifier(item: Bindable(actions).debtToShow) { DebtDetailView(debt: $0) })
    }
    
    func incomePlanDetails(_ actions: IncomePlanActions) -> some View {
        modifier(DetailModifier(item: Bindable(actions).planToShow) { IncomePlanDetailView(plan: $0) })
    }
    
    func chatDetails(_ route: Binding<ChatRoute?>) -> some View {
        modifier(DetailModifier(item: route) { AssistantView(route: $0) })
    }
    
    func recordDetails(_ route: Binding<RecordsRoute?>) -> some View {
        modifier(DetailModifier(item: route) { RecordsView(route: $0) })
    }
    
    func paymentEditor(_ actions: PaymentActions) -> some View {
        modifier(PaymentEditorModifier(actions: actions))
    }
}
