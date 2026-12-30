//
//  ShareGroup.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ShareGroup: Equatable {
    var shares: [CostShare] = []
    var summary = CostSummary()
    
    func share(id: String?) -> CostShare? {
        shares.count > 1 ? shares.first { $0.id == id } : nil
    }
    
    func contains(_ categoryID: String?, in share: CostShare) -> Bool {
        guard share.isOther else { return share.id == categoryID }
        return !shares.contains { !$0.isOther && $0.id == categoryID }
    }
    
    func filtered<Item>(_ items: [Item], by share: CostShare?, categoryID: (Item) -> String?) -> [Item] {
        guard let share else { return items }
        return items.filter { contains(categoryID($0), in: share) }
    }
    
    func color(of categoryID: String?, or fallback: ShareColor) -> ShareColor {
        let share = shares.first { !$0.isOther && $0.id == categoryID } ?? shares.first { $0.isOther }
        return share?.color ?? fallback
    }
}
