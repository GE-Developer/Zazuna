//
//  SectionTitle.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SectionTitle: View {
    let title: String
    var isSecondary = false
    
    var body: some View {
        Text(title)
            .font(isSecondary ? .headline : .title3.bold())
            .textCase(nil)
            .foregroundStyle(isSecondary ? Color.zazuna.secondaryText : Color.zazuna.mainText)
    }
}
