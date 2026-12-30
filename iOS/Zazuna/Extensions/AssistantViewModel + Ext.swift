//
//  AssistantViewModel + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

extension AssistantViewModel {
    convenience init(entry: AssistantEntry?) {
        self.init(entry: entry, route: nil, manager: .shared) { SettingsWriter().apply($0, value: $1) }
    }
    
    convenience init(route: ChatRoute) {
        self.init(entry: nil, route: route, manager: .shared) { SettingsWriter().apply($0, value: $1) }
    }
}
