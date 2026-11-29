//
//  DetailModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DetailModifier<Item: Identifiable & Hashable, Detail: View>: ViewModifier {
    @Binding var item: Item?
    
    let detail: (Item) -> Detail
    
    func body(content: Content) -> some View {
        content
            .navigationDestination(item: $item) { item in
                NavigationLazyView(detail(item))
                    .id(item.id)
            }
    }
}
