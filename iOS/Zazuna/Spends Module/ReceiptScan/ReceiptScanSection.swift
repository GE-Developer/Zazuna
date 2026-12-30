//
//  ReceiptScanSection.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ReceiptScanSection: View {
    let vm: ReceiptScanViewModel
    let currencyTitle: String
    let dateTitle: String
    let currencyOptions: [String]
    let dateOptions: [Date]
    let chooseCurrency: (String) -> Void
    let chooseDate: (Date) -> Void
    var addAsIncome: () -> Void = {}
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension ReceiptScanSection {
    private var content: some View {
        Section {
            if let thumbnail = vm.photo?.thumbnail {
                Button(action: { vm.isShowingPhoto = true }) {
                    HStack(spacing: Metrics.iconSpacing) {
                        Image(uiImage: thumbnail)
                            .resizable()
                            .scaledToFill()
                            .frame(width: Metrics.receiptThumbnail.width, height: Metrics.receiptThumbnail.height)
                            .clipShape(.rect(cornerRadius: Metrics.smallRadius))
                            .accessibilityHidden(true)
                        Text(vm.photoTitle)
                            .foregroundStyle(Color.zazuna.mainText)
                        Spacer(minLength: 0)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.pressableWide)
                .rowHeight(.field)
            }
            
            if vm.isRefund {
                refund
            }
            
            if !currencyOptions.isEmpty {
                choices(title: currencyTitle, options: currencyOptions, text: { $0 }, choose: chooseCurrency)
            }
            
            if !dateOptions.isEmpty {
                choices(title: dateTitle, options: dateOptions, text: { dayText($0) }, choose: chooseDate)
            }
        } footer: {
            FormHint(text: vm.footer)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var refund: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceS) {
            Label {
                VStack(alignment: .leading, spacing: Metrics.spaceXXS) {
                    Text(vm.refundTitle)
                        .foregroundStyle(Color.zazuna.mainText)
                    Text(vm.refundMessage)
                        .font(.footnote)
                        .foregroundStyle(Color.zazuna.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } icon: {
                Image.system.refund
                    .foregroundStyle(Color.zazuna.income)
                    .accessibilityHidden(true)
            }
            Button(action: addAsIncome) {
                Text(vm.refundAction)
                    .fontWeight(.medium)
                    .frame(maxWidth: .infinity, minHeight: Metrics.hitTarget)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .tint(Color.zazuna.income)
        }
        .padding(.vertical, Metrics.spaceS)
    }
    
    private func choices<Value: Hashable>(
        title: String,
        options: [Value],
        text: @escaping (Value) -> String,
        choose: @escaping (Value) -> Void
    ) -> some View {
        ViewThatFits(in: .horizontal) {
            choiceRow(title: title, options: options, text: text, choose: choose)
            VStack(alignment: .leading, spacing: Metrics.spaceS) {
                Text(title)
                    .foregroundStyle(Color.zazuna.secondaryText)
                choiceButtons(options: options, text: text, choose: choose)
            }
        }
        .rowHeight(.field)
    }
    
    private func choiceRow<Value: Hashable>(
        title: String,
        options: [Value],
        text: @escaping (Value) -> String,
        choose: @escaping (Value) -> Void
    ) -> some View {
        HStack(spacing: Metrics.iconSpacing) {
            Text(title)
                .foregroundStyle(Color.zazuna.secondaryText)
            Spacer(minLength: 0)
            choiceButtons(options: options, text: text, choose: choose)
        }
    }
    
    private func choiceButtons<Value: Hashable>(
        options: [Value],
        text: @escaping (Value) -> String,
        choose: @escaping (Value) -> Void
    ) -> some View {
        HStack(spacing: Metrics.spaceS) {
            ForEach(options, id: \.self) { option in
                Button(action: { choose(option) }) {
                    Text(text(option))
                        .chipShape()
                        .foregroundStyle(Color.zazuna.mainText)
                        .background(Color.zazuna.background, in: .capsule)
                }
                .buttonStyle(.pressable)
            }
        }
    }
}

// MARK: - Logic
extension ReceiptScanSection {
    private func dayText(_ date: Date) -> String {
        Formatters.current.day.string(date)
    }
}
