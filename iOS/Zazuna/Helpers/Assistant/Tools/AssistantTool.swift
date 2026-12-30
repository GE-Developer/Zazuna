//
//  AssistantTool.swift
//  Zazuna
//
//  Created by GE-Developer
//

protocol AssistantTool: Sendable {
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput
}
