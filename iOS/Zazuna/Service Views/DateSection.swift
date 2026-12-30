//
//  DateSection.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DateSection: View {
    let title: String
    let latest: Date
    var hint: String?
    
    @Binding var date: Date
    
    var body: some View {
        Section {
            DatePicker(title, selection: $date, in: ...latest, displayedComponents: .date)
                .rowHeight(.field)
        } footer: {
            FormHint(text: hint)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
}
