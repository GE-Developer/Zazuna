//
//  CardActions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct CardActions {
    let tap: (UUID, CardTap) -> Void
    let rerun: (UUID, AssistantOp) -> Void
    let run: (AssistantOp, String) -> Void
    let post: (String) -> Void
    let open: (TargetRef) -> Void
    let edit: (TargetRef) -> Void
    let link: (LinkCard) -> Void
    let records: (RecordsRoute) -> Void
}
