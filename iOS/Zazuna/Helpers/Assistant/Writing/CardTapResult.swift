//
//  CardTapResult.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum CardTapResult: Equatable {
    case ignored
    case done
    case updated
    case already
    case gone
    case paywall
    case form(FormRequest)
    case confirm(PendingDeletion)
    case change(PendingChange)
    case failed
}
