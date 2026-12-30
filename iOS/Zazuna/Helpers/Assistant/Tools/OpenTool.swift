//
//  OpenTool.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct OpenTool: AssistantTool {
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        ToolOutput(cards: [.link(link(for: op, maps: maps, snapshot: snapshot))])
    }
    
    static func screen(of type: TargetType, direction: MoveDirection?) -> AssistantScreen {
        switch type {
        case .spend: .oneTime
        case .income: .oneTimeIncome
        case .subscription: .subscriptions
        case .bill: .bills
        case .regularIncome: .regularIncome
        case .goal, .goalMove: .goals
        case .debt, .repayment: AssistantScreen(direction?.debtKind ?? .borrowed)
        case .asset, .ledgerEntry: .assets
        case .category: .categories
        case .balance: .balance
        case .imports: .imports
        case .settings: .settings
        }
    }
    
    static func instead(of op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        var open = op
        open.kind = .open
        return OpenTool().run(open, maps: maps, snapshot: snapshot)
    }
    
    private func link(for op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> LinkCard {
        guard let type = op.targetType else { return LinkCard(screen: op.screen) }
        
        let screen = op.screen ?? Self.screen(of: type, direction: op.direction)
        switch type {
        case .category:
            let category = maps.categories[op.ref].flatMap { id in snapshot.categories.first { $0.id == id } }
            return LinkCard(screen: .categories, kind: category?.kind)
        case .balance, .imports, .settings:
            return LinkCard(screen: screen)
        default:
            guard case .one(let target) = AssistantSelector.resolve(op, type: type, maps: maps, snapshot: snapshot) else {
                return LinkCard(screen: screen)
            }
            return LinkCard(screen: op.screen, target: target)
        }
    }
}
