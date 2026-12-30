//
//  CostFooter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CostFooter<Link: View>: View {
    let notes: [String]
    
    @ViewBuilder let link: Link
    
    private let spacing = Metrics.spaceM
    private let separator = "\u{2003}"
    
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: spacing) {
            if !notes.isEmpty {
                Text(notes.joined(separator: separator))
            }
            
            link
        }
        .fitsOneLine()
    }
}

extension CostFooter where Link == EmptyView {
    init(notes: [String]) {
        self.init(notes: notes) { EmptyView() }
    }
    
    init(note: String?) {
        self.init(notes: [note].compactMap(\.self))
    }
}
