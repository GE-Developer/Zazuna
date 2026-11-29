//
//  ExpensePreset.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum ExpensePreset: String, Codable, CaseIterable, Identifiable {
    case rent
    case mortgage
    case buildingFees
    case electricity
    case gas
    case water
    case heating
    case garbage
    case internet
    case mobile
    case loan
    case creditCard
    case installments
    case carInsurance
    case healthInsurance
    case homeInsurance
    case propertyTax
    case incomeTax
    case parking
    case transitPass
    case carService
    case school
    case courses
    case doctor
    case kindergarten
    case childSupport
    
    var id: String { rawValue }
    
    var category: DefaultCategory {
        switch self {
        case .rent, .mortgage, .buildingFees: .housing
        case .electricity, .gas, .water, .heating, .garbage: .utilities
        case .internet, .mobile: .communication
        case .loan, .creditCard, .installments: .loans
        case .carInsurance, .healthInsurance, .homeInsurance: .insurance
        case .propertyTax, .incomeTax: .taxes
        case .parking, .transitPass, .carService: .transport
        case .school, .courses: .education
        case .doctor: .health
        case .kindergarten, .childSupport: .family
        }
    }
    
    var cycle: BillingCycle {
        switch self {
        case .carInsurance, .healthInsurance, .homeInsurance, .propertyTax, .incomeTax, .carService: .yearly
        default: .monthly
        }
    }
    
    var colorHex: String {
        switch category {
        case .housing: "2A78D6"
        case .utilities: "D9581F"
        case .communication: "158F63"
        case .loans: "B88200"
        case .insurance: "C94F7F"
        case .taxes: "0A7A0A"
        case .transport: "6250D6"
        case .education: "D63F3E"
        case .health: "0B8F8C"
        case .family: "8A3FD1"
        default: ""
        }
    }
    
    @MainActor
    var title: String {
        switch self {
        case .rent: L10n("ExpensePreset.rent")
        case .mortgage: L10n("ExpensePreset.mortgage")
        case .buildingFees: L10n("ExpensePreset.buildingFees")
        case .electricity: L10n("ExpensePreset.electricity")
        case .gas: L10n("ExpensePreset.gas")
        case .water: L10n("ExpensePreset.water")
        case .heating: L10n("ExpensePreset.heating")
        case .garbage: L10n("ExpensePreset.garbage")
        case .internet: L10n("ExpensePreset.internet")
        case .mobile: L10n("ExpensePreset.mobile")
        case .loan: L10n("ExpensePreset.loan")
        case .creditCard: L10n("ExpensePreset.creditCard")
        case .installments: L10n("ExpensePreset.installments")
        case .carInsurance: L10n("ExpensePreset.carInsurance")
        case .healthInsurance: L10n("ExpensePreset.healthInsurance")
        case .homeInsurance: L10n("ExpensePreset.homeInsurance")
        case .propertyTax: L10n("ExpensePreset.propertyTax")
        case .incomeTax: L10n("ExpensePreset.incomeTax")
        case .parking: L10n("ExpensePreset.parking")
        case .transitPass: L10n("ExpensePreset.transitPass")
        case .carService: L10n("ExpensePreset.carService")
        case .school: L10n("ExpensePreset.school")
        case .courses: L10n("ExpensePreset.courses")
        case .doctor: L10n("ExpensePreset.doctor")
        case .kindergarten: L10n("ExpensePreset.kindergarten")
        case .childSupport: L10n("ExpensePreset.childSupport")
        }
    }
}
