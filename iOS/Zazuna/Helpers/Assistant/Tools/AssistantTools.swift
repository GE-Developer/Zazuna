//
//  AssistantTools.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AssistantTools {
    static func run(_ ops: [AssistantOp], maps: ContextMaps, snapshot: AssistantSnapshot) -> [ToolOutput] {
        ops.map { op in
            tool(for: op.kind).run(op, maps: maps, snapshot: snapshot)
        }
    }
    
    private static func tool(for kind: OpKind) -> any AssistantTool {
        switch kind {
        case .search: SearchTool()
        case .review: ReviewTool()
        case .show: ShowTool()
        case .add: AddTool()
        case .edit: EditTool()
        case .act: ActTool()
        case .delete: DeleteTool()
        case .open: OpenTool()
        }
    }
}
