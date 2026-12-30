//
//  FormRequest.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct FormRequest: Identifiable, Equatable {
    let id: UUID
    let messageID: UUID
    let row: Int
    let form: RecordForm
    let target: TargetRef?
}
