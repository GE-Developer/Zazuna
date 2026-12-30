//
//  WriteRowItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct WriteRowItem: Identifiable, Equatable {
    var isTicked: Bool?
    var change: ChangeLineItem?
    
    let id: Int
    let record: CardRowItem?
    let effect: String?
    let status: CardStatusItem?
    let button: CardButtonItem?
    let editedRef: TargetRef?
}
