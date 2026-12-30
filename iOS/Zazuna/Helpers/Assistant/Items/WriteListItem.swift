//
//  WriteListItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct WriteListItem: Equatable {
    var hasTicks: Bool {
        rows.contains { $0.isTicked != nil }
    }
    
    let title: String?
    let lines: [ChangeLineItem]
    let rows: [WriteRowItem]
    let moreTitle: String
    let note: String?
    let button: CardButtonItem?
    let emptyText: String
    let search: CardChipItem?
    
    func summary(verb: String) -> String {
        guard !rows.isEmpty else { return emptyText }
        guard lines.isEmpty else { return ([button?.title].compactMap(\.self) + lines.map { $0.text }).joined(separator: ", ") }
        
        let status = rows.count == 1 ? rows.first?.status?.text : nil
        return ([verb] + rows.compactMap { $0.record?.name } + [status].compactMap(\.self)).joined(separator: ", ")
    }
}
