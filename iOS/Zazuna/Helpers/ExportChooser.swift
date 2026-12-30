//
//  ExportChooser.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ExportChooser {
    var chosen: [ExportSection] {
        ExportSection.allCases.filter { isOn($0) }
    }
    
    let counts: [ExportSection: Int]
    let excluded: Set<ExportSection>
    
    func isAvailable(_ section: ExportSection) -> Bool {
        counts[section, default: 0] > 0
    }
    
    func isOn(_ section: ExportSection) -> Bool {
        isAvailable(section) && !excluded.contains(section)
    }
}
