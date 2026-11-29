//
//  CurrencyLink.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CurrencyLink: View {
    let title: String
    
    @Binding var selection: String
    
    var body: some View {
        NavigationLink {
            NavigationLazyView(CurrencyPickerView(selection: $selection))
        } label: {
            LabeledContent(title, value: selection)
                .rowHeight(.field)
        }
    }
}
