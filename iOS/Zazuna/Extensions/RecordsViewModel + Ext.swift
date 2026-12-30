//
//  RecordsViewModel + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

extension RecordsViewModel {
    convenience init(route: RecordsRoute) {
        self.init(route: route, manager: .shared)
    }
}
