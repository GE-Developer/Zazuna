//
//  Image + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension Image {
    static let system = SystemImage()
    static let brandLogo = Image("Logo")
    static let launchLogo = Image("Launch Logo")
    static let developer = Image("Developer")
    
    static func logo(_ name: String) -> Image {
        Image("logo-\(name)")
    }
    
    static func appIcon(_ icon: AppIcon) -> Image {
        Image(icon.previewName)
    }
    
    static func remote(_ image: CGImage) -> Image {
        Image(decorative: image, scale: 1)
    }
}

struct SystemImage {
    let more = Image(systemName: "ellipsis")
    let card = Image(systemName: "creditcard")
    let currency = Image(systemName: "dollarsign.circle")
    let search = Image(systemName: "magnifyingglass")
    let checkmark = Image(systemName: "checkmark")
    let selected = Image(systemName: "checkmark.circle.fill")
    let plus = Image(systemName: "plus")
    let backspace = Image(systemName: "delete.left")
    let trash = Image(systemName: "trash")
    let settings = Image(systemName: "gearshape")
    let assets = Image(systemName: "briefcase.fill")
    let income = Image(systemName: "tray.and.arrow.down")
    let expand = Image(systemName: "chevron.down")
    let selector = Image(systemName: "chevron.up.chevron.down")
    let close = Image(systemName: "xmark")
    let premium = Image(systemName: "sparkles")
    let lock = Image(systemName: "lock.fill")
    let unlock = Image(systemName: "lock.open.fill")
    let chevron = Image(systemName: "chevron.forward")
    let manage = Image(systemName: "gearshape.2")
    let sources = Image(systemName: "cylinder.split.1x2")
    let privacy = Image(systemName: "hand.raised")
    let terms = Image(systemName: "doc.text")
    let project = Image(systemName: "hammer")
    let rate = Image(systemName: "star")
    let kind = Image(systemName: "square.grid.2x2")
    let endDate = Image(systemName: "flag.checkered")
    let remaining = Image(systemName: "hourglass")
    let sort = Image(systemName: "arrow.up.arrow.down")
    let appearance = Image(systemName: "paintpalette")
    let language = Image(systemName: "globe")
    let noFlag = Image(systemName: "globe")
    let haptics = Image(systemName: "hand.tap")
    let edit = Image(systemName: "pencil")
    let share = Image(systemName: "square.and.arrow.up")
    let importData = Image(systemName: "square.and.arrow.down")
    let ai = Image(systemName: "sparkles")
    let storeFailure = Image(systemName: "externaldrive.badge.exclamationmark")
    let purpose = Image(systemName: "text.quote")
    let category = Image(systemName: "folder")
    let calendar = Image(systemName: "calendar")
    let link = Image(systemName: "link")
    let reminder = Image(systemName: "bell")
    let allPaid = Image(systemName: "checkmark.seal")
    let spends = Image(systemName: "cart")
    let recurring = Image(systemName: "arrow.triangle.2.circlepath")
    let paid = Image(systemName: "checkmark.circle")
    let repeatSpend = Image(systemName: "arrow.clockwise")
    let compare = Image(systemName: "chart.bar.xaxis")
    let newSpend = Image(systemName: "cart.badge.plus")
    let addCircle = Image(systemName: "plus.circle.fill")
    let skip = Image(systemName: "forward.end")
    let forecast = Image(systemName: "calendar.badge.clock")
    let back = Image(systemName: "chevron.backward")
    let table = Image(systemName: "tablecells")
    let restore = Image(systemName: "arrow.uturn.backward")
    
    func expense(_ preset: ExpensePreset) -> Image {
        switch preset {
        case .rent: Image(systemName: "key")
        case .mortgage: Image(systemName: "house")
        case .buildingFees: Image(systemName: "building.2")
        case .electricity: Image(systemName: "bolt")
        case .gas: Image(systemName: "flame")
        case .water: Image(systemName: "drop")
        case .heating: Image(systemName: "thermometer.medium")
        case .garbage: Image(systemName: "trash")
        case .internet: Image(systemName: "wifi")
        case .mobile: Image(systemName: "iphone")
        case .loan: Image(systemName: "banknote")
        case .creditCard: Image(systemName: "creditcard")
        case .installments: Image(systemName: "cart")
        case .carInsurance: Image(systemName: "car")
        case .healthInsurance: Image(systemName: "cross.case")
        case .homeInsurance: Image(systemName: "house.lodge")
        case .propertyTax: Image(systemName: "building.columns")
        case .incomeTax: Image(systemName: "doc.text")
        case .parking: Image(systemName: "parkingsign")
        case .transitPass: Image(systemName: "bus")
        case .carService: Image(systemName: "wrench.and.screwdriver")
        case .school: Image(systemName: "book")
        case .courses: Image(systemName: "graduationcap")
        case .doctor: Image(systemName: "stethoscope")
        case .kindergarten: Image(systemName: "figure.and.child.holdinghands")
        case .childSupport: Image(systemName: "person.2")
        }
    }
    
    func flow(_ kind: CategoryKind) -> Image {
        switch kind {
        case .subscription: recurring
        case .expense: Image(systemName: "house")
        case .spending: spends
        case .income: income
        }
    }
    
    func category(_ category: PaymentCategory?) -> Image {
        guard let category else { return Image(systemName: "ellipsis.circle") }
        
        return switch category.preset {
        case .entertainment: Image(systemName: "film")
        case .fitness: Image(systemName: "figure.run")
        case .lifestyle: Image(systemName: "sparkles")
        case .productivity: Image(systemName: "checklist")
        case .food: Image(systemName: "fork.knife")
        case .home, .housing: Image(systemName: "house")
        case .finance: Image(systemName: "chart.pie")
        case .shopping: Image(systemName: "bag")
        case .social: Image(systemName: "person.2")
        case .cloud: Image(systemName: "icloud")
        case .utilities: Image(systemName: "bolt")
        case .communication: Image(systemName: "phone")
        case .loans: Image(systemName: "banknote")
        case .insurance: Image(systemName: "shield")
        case .taxes: Image(systemName: "building.columns")
        case .transport: Image(systemName: "car")
        case .education: Image(systemName: "graduationcap")
        case .health: Image(systemName: "stethoscope")
        case .family: Image(systemName: "figure.and.child.holdinghands")
        case .groceries: Image(systemName: "basket")
        case .dining: Image(systemName: "cup.and.saucer")
        case .rides: Image(systemName: "tram")
        case .purchases: Image(systemName: "bag")
        case .leisure: Image(systemName: "ticket")
        case .household: Image(systemName: "house")
        case .wellness: Image(systemName: "cross.case")
        case .gifts, .presents: Image(systemName: "gift")
        case .salary: Image(systemName: "briefcase")
        case .bonus: Image(systemName: "rosette")
        case .sideJob: Image(systemName: "laptopcomputer")
        case .cashback: Image(systemName: "creditcard")
        case .interest: Image(systemName: "percent")
        case .refunds: Image(systemName: "arrow.uturn.backward")
        case .sales: Image(systemName: "shippingbox")
        default: Image(systemName: "tag")
        }
    }
    
    func asset(_ icon: AssetIcon) -> Image {
        switch icon {
        case .house: Image(systemName: "house")
        case .apartment: Image(systemName: "building.2")
        case .land: Image(systemName: "tree")
        case .garage: Image(systemName: "door.garage.closed")
        case .car: Image(systemName: "car")
        case .scooter: Image(systemName: "scooter")
        case .bicycle: Image(systemName: "bicycle")
        case .boat: Image(systemName: "sailboat")
        case .bank: Image(systemName: "building.columns")
        case .interest: Image(systemName: "percent")
        case .cash: Image(systemName: "banknote")
        case .card: Image(systemName: "creditcard")
        case .stocks: Image(systemName: "chart.line.uptrend.xyaxis")
        case .crypto: Image(systemName: "bitcoinsign.circle")
        case .store: Image(systemName: "storefront")
        case .briefcase: Image(systemName: "briefcase")
        case .jewelry: Image(systemName: "crown")
        case .watch: Image(systemName: "watch.analog")
        case .art: Image(systemName: "photo.artframe")
        case .computer: Image(systemName: "laptopcomputer")
        case .camera: Image(systemName: "camera")
        case .furniture: Image(systemName: "sofa")
        case .box: Image(systemName: "shippingbox")
        case .lent: Image(systemName: "person.2")
        }
    }
    
    func benefit(_ benefit: PremiumBenefit) -> Image {
        switch benefit {
        case .payments: Image(systemName: "infinity")
        case .reminders: Image(systemName: "bell.badge")
        case .trends: Image(systemName: "chart.line.uptrend.xyaxis")
        case .compare: Image(systemName: "chart.bar.xaxis")
        case .widgets: Image(systemName: "rectangle.3.group")
        case .export: Image(systemName: "tablecells")
        case .appIcon: Image(systemName: "moon.circle")
        }
    }
    
    func orbit(_ item: PremiumOrbitItem) -> Image {
        switch item {
        case .movies: Image(systemName: "film")
        case .home: Image(systemName: "house.fill")
        case .music: Image(systemName: "music.note")
        case .electricity: Image(systemName: "bolt.fill")
        case .games: Image(systemName: "gamecontroller.fill")
        case .internet: Image(systemName: "wifi")
        case .car: Image(systemName: "car.fill")
        case .cloud: Image(systemName: "cloud.fill")
        }
    }
    
    func theme(_ theme: AppTheme) -> Image {
        switch theme {
        case .system: Image(systemName: "circle.lefthalf.filled")
        case .light: Image(systemName: "sun.max")
        case .dark: Image(systemName: "moon")
        }
    }
    
    func activity(isActive: Bool) -> Image {
        Image(systemName: isActive ? "pause.circle" : "play.circle")
    }
}
