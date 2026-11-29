//
//  MoreBadge.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct MoreBadge: View {
    let count: Int
    
    var body: some View {
        if count > 0 {
            content
        }
    }
}

// MARK: - Builder
extension MoreBadge {
    private var content: some View {
        Text(verbatim: "+\(count)")
            .font(.caption2.bold())
            .fontDesign(.rounded)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(Color.zazuna.timeline, in: .capsule)
            .fixedSize()
    }
}
