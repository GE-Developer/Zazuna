//
//  DeletionCardView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DeletionCardView: View {
    let item: DeletionCardItem
    let actions: CardActions
    let canRun: Bool
    
    var body: some View {
        WriteListView(item: item.list, canRun: canRun, tap: { actions.tap(item.id, $0) }, open: actions.open, edit: actions.edit, run: actions.run)
    }
}
