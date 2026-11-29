//
//  LedgerAddMenu.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct LedgerAddMenu: View {
    let vm: AssetDetailViewModel
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension LedgerAddMenu {
    private var content: some View {
        ForEach(vm.addKinds) { kind in
            Button(action: { vm.add(kind) }) {
                IconLabel(title: vm.title(of: kind), image: Image.system.entryKind(kind))
            }
        }
    }
}
