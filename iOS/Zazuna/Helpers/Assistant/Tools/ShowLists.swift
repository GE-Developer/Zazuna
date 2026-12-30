//
//  ShowLists.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ShowLists: AssistantTool {
    private let itemLimit = 20
    
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        switch op.showType {
        case .settings: settings(op: op, snapshot: snapshot)
        case .imports: imports(op: op, snapshot: snapshot)
        default: categories(op: op, snapshot: snapshot)
        }
    }
    
    private func categories(op: AssistantOp, snapshot: AssistantSnapshot) -> ToolOutput {
        let categories = snapshot.categories.filter { op.kinds.isEmpty || op.kinds.contains($0.kind) }
        var card = ShowTool.card(.categories, snapshot: snapshot)
        var section = ResultSection(
            opLine: ShowTool.line(.categories, op: op, parts: ["by kind, in the app's order"]),
            rows: [],
            facts: [ResultFact(label: "categories in total", value: .count(categories.count))]
        )
        
        card.query = ShowQuery(kinds: op.kinds)
        card.figures = [CardFigure(key: .count, value: .count(categories.count))]
        card.items = categories.prefix(itemLimit).map { .category($0.id) }
        for category in categories {
            AssistantResults.add(ResultRow(name: snapshot.categoryNames[category.id] ?? "", codes: ["category", KindCode(category.kind).word]), to: &section)
        }
        
        return ShowTool.output(card, section: section, isEmpty: categories.isEmpty)
    }
    
    private func settings(op: AssistantOp, snapshot: AssistantSnapshot) -> ToolOutput {
        let settings = snapshot.settings
        var section = ResultSection(
            opLine: "",
            rows: [],
            facts: [ResultFact(label: "background intensity", value: .percent(Int((settings.backgroundIntensity * 100).rounded())))]
        )
        let name = snapshot.name.flatMap { AssistantResults.add(ResultRow(name: $0, codes: ["name"]), to: &section) }
        
        section.opLine = ShowTool.line(.settings, op: op, parts: [
            "main currency \(snapshot.currency.baseCode)",
            "entry currency " + (settings.entryChoice == nil ? "as main" : snapshot.entryCode),
            "balance " + state(snapshot.isBalanceOn),
            "theme \(settings.theme.rawValue)",
            "accent \(settings.accent.rawValue)",
            "app icon \(settings.appIcon.rawValue)",
            "background animation " + state(settings.isBackgroundAnimated),
            "haptics " + state(settings.isHapticsOn),
            "language \(settings.languageID)",
            name.map { "name " + AssistantResults.handle(of: $0) } ?? "no name"
        ])
        return ShowTool.output(ShowTool.card(.settings, snapshot: snapshot), section: section)
    }
    
    private func imports(op: AssistantOp, snapshot: AssistantSnapshot) -> ToolOutput {
        let records = snapshot.imports
        var card = ShowTool.card(.imports, snapshot: snapshot)
        var section = ResultSection(
            opLine: ShowTool.line(.imports, op: op, parts: [records.isEmpty ? "none on this device" : "this device only, newest first"]),
            rows: [],
            facts: [ResultFact(label: "imports", value: .count(records.count))]
        )
        
        card.figures = [CardFigure(key: .count, value: .count(records.count))]
        for record in records {
            guard let row = AssistantResults.add(ResultRow(name: record.files.joined(separator: ", "), codes: ["import"]), to: &section) else { continue }
            section.facts.append(ResultFact(row: row, label: "date", value: .day(snapshot.calendar.dayString(from: record.date))))
            section.facts.append(ResultFact(row: row, label: "records", value: .count(record.count)))
        }
        
        return ShowTool.output(card, section: section, isEmpty: records.isEmpty)
    }
    
    private func state(_ isOn: Bool) -> String {
        isOn ? "on" : "off"
    }
}
