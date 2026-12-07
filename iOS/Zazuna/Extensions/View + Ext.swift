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
    func readableTabBar() -> some View {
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
    
    func listScreenStyle(glow: [Color] = []) -> some View {
        scrollContentBackground(.hidden)
            .scrollIndicators(.never)
            .modifier(ReadableWidthModifier())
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
    
    func rowHeight(_ height: RowHeight) -> some View {
        frame(minHeight: height.rawValue)
    }

    func rowPadding() -> some View {
        padding(.horizontal, Metrics.cardInset)
            .padding(.vertical, Metrics.rowInset)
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
        contentMargins(.top, 8, for: .scrollContent)
    }
    
    func emptyState<EmptyState: View>(
        _ isEmpty: Bool,
        @ViewBuilder content: () -> EmptyState
    ) -> some View {
        modifier(EmptyStateModifier(isEmpty: isEmpty, emptyState: content()))
    }
    
    @ViewBuilder
    func pinnedSearch(text: Binding<String>, isPresented: Binding<Bool>, prompt: String) -> some View {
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
    
    func searchOnDemand(
        isShown: Binding<Bool>,
        text: Binding<String>,
        isPresented: Binding<Bool>,
        prompt: String
    ) -> some View {
        modifier(SearchOnDemandModifier(isShown: isShown, text: text, isPresented: isPresented, prompt: prompt))
    }
    
    func paywall(_ reason: Binding<PaywallReason?>, onDismiss: @escaping () -> Void = {}) -> some View {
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
    
    func deleteAlert<Item>(
        _ request: DeleteRequest<Item>,
        message: @escaping (Item) -> String,
        action: @escaping (Item) -> Void
    ) -> some View {
        modifier(DeleteAlertModifier(request: request, message: message, action: action))
    }
    
    func changeErrorAlert(_ changes: ChangeRunner) -> some View {
        modifier(ChangeErrorModifier(changes: changes))
    }
    
    func paymentAlerts(_ actions: PaymentActions) -> some View {
        modifier(PaymentAlertsModifier(actions: actions))
    }
    
    func assetAlerts(_ actions: AssetActions) -> some View {
        modifier(AssetAlertsModifier(actions: actions))
    }
    
    func categoriesSheet(isPresented: Binding<Bool>, kind: CategoryKind, onCreate: @escaping (UUID) -> Void) -> some View {
        modifier(CategoriesSheetModifier(isPresented: isPresented, kind: kind, onCreate: onCreate))
    }
    
    func closableSheet<Sheet: View>(isPresented: Binding<Bool>, closeTitle: String, @ViewBuilder content: @escaping () -> Sheet) -> some View {
        modifier(ClosableSheetModifier(isPresented: isPresented, closeTitle: closeTitle, sheet: content))
    }
    
    func onDayChange(perform action: @escaping () -> Void) -> some View {
        modifier(DayChangeModifier(action: action))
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
    
    func spendAlerts(_ actions: SpendActions) -> some View {
        modifier(SpendAlertsModifier(actions: actions))
    }
    
    func inputForm(
        focus: FocusState<InputField?>.Binding,
        titles: FormTitles,
        canSave: Bool,
        hasChanges: Bool,
        isCloseShown: Bool = true,
        save: @escaping () -> Bool,
        finish: @escaping () -> Void
    ) -> some View {
        modifier(InputFormModifier(
            focus: focus,
            titles: titles,
            canSave: canSave,
            hasChanges: hasChanges,
            isCloseShown: isCloseShown,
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
    
    func discardAlert(isPresented: Binding<Bool>, titles: FormTitles, discard: @escaping () -> Void) -> some View {
        modifier(DiscardAlertModifier(isPresented: isPresented, titles: titles, discard: discard))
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
    
    func assetDetails(_ actions: AssetActions) -> some View {
        modifier(DetailModifier(item: Bindable(actions).assetToShow) { AssetDetailView(asset: $0) })
    }
    
    func entryAlerts(_ actions: AssetEntryActions) -> some View {
        modifier(AssetEntryAlertsModifier(actions: actions))
    }
    
    func entryDetails(_ actions: AssetEntryActions) -> some View {
        modifier(DetailModifier(item: Bindable(actions).entryToShow) { AssetEntryDetailView(entry: $0) })
    }
    
    func goalAlerts(_ actions: GoalActions) -> some View {
        modifier(GoalAlertsModifier(actions: actions))
    }
    
    func goalMoveAlerts(_ actions: GoalMoveActions) -> some View {
        modifier(GoalMoveAlertsModifier(actions: actions))
    }
    
    func goalDetails(_ actions: GoalActions) -> some View {
        modifier(DetailModifier(item: Bindable(actions).goalToShow) { GoalDetailView(goal: $0) })
    }
    
    func debtAlerts(_ actions: DebtActions) -> some View {
        modifier(DebtAlertsModifier(actions: actions))
    }
    
    func debtPaymentAlerts(_ actions: DebtPaymentActions) -> some View {
        modifier(DebtPaymentAlertsModifier(actions: actions))
    }
    
    func debtDetails(_ actions: DebtActions) -> some View {
        modifier(DetailModifier(item: Bindable(actions).debtToShow) { DebtDetailView(debt: $0) })
    }
    
    func incomePlanAlerts(_ actions: IncomePlanActions) -> some View {
        modifier(IncomePlanAlertsModifier(actions: actions))
    }
    
    func incomePlanDetails(_ actions: IncomePlanActions) -> some View {
        modifier(DetailModifier(item: Bindable(actions).planToShow) { IncomePlanDetailView(plan: $0) })
    }
    
    func paymentEditor(_ actions: PaymentActions) -> some View {
        modifier(PaymentEditorModifier(actions: actions))
    }
}
