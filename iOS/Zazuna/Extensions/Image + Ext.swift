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
    var totalsMatch: Image {
        seal
    }
    
    var totalsDiffer: Image {
        warningSign
    }
    
    var premium: Image {
        sparkles
    }
    
    var terms: Image {
        document
    }
    
    var project: Image {
        hammer
    }
    
    var rate: Image {
        star
    }
    
    var language: Image {
        globe
    }
    
    var noFlag: Image {
        globe
    }
    
    var ai: Image {
        sparkles
    }
    
    var allPaid: Image {
        seal
    }
    
    var moreCategories: Image {
        kind
    }
    
    var spends: Image {
        cart
    }
    
    var compare: Image {
        barChart
    }
    
    var restore: Image {
        undo
    }
    
    let more = Image(systemName: "ellipsis")
    let card = Image(systemName: "creditcard")
    let currency = Image(systemName: "dollarsign.circle")
    let search = Image(systemName: "magnifyingglass")
    let checkmark = Image(systemName: "checkmark")
    let selected = Image(systemName: "checkmark.circle.fill")
    let unselected = Image(systemName: "circle")
    let send = Image(systemName: "arrow.up.circle.fill")
    let stopReading = Image(systemName: "stop.circle.fill")
    let tip = Image(systemName: "lightbulb")
    let refund = Image(systemName: "arrow.uturn.backward.circle")
    let plus = Image(systemName: "plus")
    let backspace = Image(systemName: "delete.left")
    let trash = Image(systemName: "trash")
    let settings = Image(systemName: "gearshape")
    let assets = Image(systemName: "briefcase.fill")
    let income = Image(systemName: "tray.and.arrow.down")
    let expand = Image(systemName: "chevron.down")
    let selector = Image(systemName: "chevron.up.chevron.down")
    let close = Image(systemName: "xmark")
    let family = Image(systemName: "person.2.fill")
    let member = Image(systemName: "person.fill")
    let lock = Image(systemName: "lock.fill")
    let unlock = Image(systemName: "lock.open.fill")
    let chevron = Image(systemName: "chevron.forward")
    let arrow = Image(systemName: "arrow.forward")
    let manage = Image(systemName: "gearshape.2")
    let sources = Image(systemName: "cylinder.split.1x2")
    let privacy = Image(systemName: "hand.raised")
    let kind = Image(systemName: "square.grid.2x2")
    let endDate = Image(systemName: "flag.checkered")
    let remaining = Image(systemName: "hourglass")
    let sort = Image(systemName: "arrow.up.arrow.down")
    let appearance = Image(systemName: "paintpalette")
    let haptics = Image(systemName: "hand.tap")
    let edit = Image(systemName: "pencil")
    let share = Image(systemName: "square.and.arrow.up")
    let importData = Image(systemName: "square.and.arrow.down")
    let camera = Image(systemName: "camera")
    let photos = Image(systemName: "photo.on.rectangle")
    let storeFailure = Image(systemName: "externaldrive.badge.exclamationmark")
    let purpose = Image(systemName: "text.quote")
    let category = Image(systemName: "folder")
    let calendar = Image(systemName: "calendar")
    let link = Image(systemName: "link")
    let reminder = Image(systemName: "bell")
    let recurring = Image(systemName: "arrow.triangle.2.circlepath")
    let paid = Image(systemName: "checkmark.circle")
    let repeatSpend = Image(systemName: "arrow.clockwise")
    let newSpend = Image(systemName: "cart.badge.plus")
    let addCircle = Image(systemName: "plus.circle.fill")
    let skip = Image(systemName: "forward.end")
    let back = Image(systemName: "chevron.backward")
    let table = Image(systemName: "tablecells")
    let house = Image(systemName: "house")
    let bank = Image(systemName: "building.columns")
    let banknote = Image(systemName: "banknote")
    let car = Image(systemName: "car")
    let cart = Image(systemName: "cart")
    let people = Image(systemName: "person.2")
    let sparkles = Image(systemName: "sparkles")
    let graduationCap = Image(systemName: "graduationcap")
    let document = Image(systemName: "doc.text")
    let key = Image(systemName: "key")
    let seal = Image(systemName: "checkmark.seal")
    let barChart = Image(systemName: "chart.bar.xaxis")
    let bolt = Image(systemName: "bolt")
    let bag = Image(systemName: "bag")
    let shield = Image(systemName: "shield")
    let laptop = Image(systemName: "laptopcomputer")
    let percent = Image(systemName: "percent")
    let box = Image(systemName: "shippingbox")
    let trendLine = Image(systemName: "chart.line.uptrend.xyaxis")
    let gift = Image(systemName: "gift")
    let tag = Image(systemName: "tag")
    let plusCircle = Image(systemName: "plus.circle")
    let minusCircle = Image(systemName: "minus.circle")
    let flag = Image(systemName: "flag")
    let warningSign = Image(systemName: "exclamationmark.triangle")
    let hammer = Image(systemName: "hammer")
    let star = Image(systemName: "star")
    let globe = Image(systemName: "globe")
    let undo = Image(systemName: "arrow.uturn.backward")
    let buildings = Image(systemName: "building.2")
    let drop = Image(systemName: "drop")
    let wifi = Image(systemName: "wifi")
    let mobile = Image(systemName: "iphone")
    let firstAid = Image(systemName: "cross.case")
    let parking = Image(systemName: "parkingsign")
    let tools = Image(systemName: "wrench.and.screwdriver")
    let stethoscope = Image(systemName: "stethoscope")
    let childCare = Image(systemName: "figure.and.child.holdinghands")
    let ellipsisCircle = Image(systemName: "ellipsis.circle")
    let film = Image(systemName: "film")
    let pieChart = Image(systemName: "chart.pie")
    let ticket = Image(systemName: "ticket")
    let briefcase = Image(systemName: "briefcase")
    let target = Image(systemName: "target")
    
    func expense(_ preset: ExpensePreset) -> Image {
        switch preset {
        case .rent: key
        case .mortgage: house
        case .buildingFees: buildings
        case .electricity: bolt
        case .gas: Image(systemName: "flame")
        case .water: drop
        case .heating: Image(systemName: "thermometer.medium")
        case .garbage: trash
        case .internet: wifi
        case .mobile: mobile
        case .loan: banknote
        case .creditCard: card
        case .installments: cart
        case .carInsurance: car
        case .healthInsurance: firstAid
        case .homeInsurance: Image(systemName: "house.lodge")
        case .propertyTax: bank
        case .incomeTax: document
        case .parking: parking
        case .transitPass: Image(systemName: "bus")
        case .carService: tools
        case .school: Image(systemName: "book")
        case .courses: graduationCap
        case .doctor: stethoscope
        case .kindergarten: childCare
        case .childSupport: people
        }
    }
    
    func flow(_ kind: CategoryKind) -> Image {
        switch kind {
        case .subscription: recurring
        case .expense: house
        case .spending: spends
        case .income: income
        }
    }
    
    func category(_ category: PaymentCategory?) -> Image {
        guard let category else { return ellipsisCircle }
        
        return switch category.preset {
        case .entertainment: film
        case .fitness: Image(systemName: "figure.run")
        case .lifestyle: sparkles
        case .productivity: Image(systemName: "checklist")
        case .food: Image(systemName: "fork.knife")
        case .home, .housing: house
        case .finance: pieChart
        case .shopping: bag
        case .social: people
        case .cloud: Image(systemName: "icloud")
        case .utilities: bolt
        case .communication: Image(systemName: "phone")
        case .loans: banknote
        case .insurance: shield
        case .taxes: bank
        case .transport: car
        case .education: graduationCap
        case .health: stethoscope
        case .family: childCare
        case .groceries: Image(systemName: "basket")
        case .dining: Image(systemName: "cup.and.saucer")
        case .rides: Image(systemName: "tram")
        case .purchases: bag
        case .leisure: ticket
        case .household: house
        case .wellness: firstAid
        case .gifts, .presents: gift
        case .salary: briefcase
        case .bonus: Image(systemName: "rosette")
        case .sideJob: laptop
        case .cashback: card
        case .interest: percent
        case .refunds: undo
        case .sales: box
        default: tag
        }
    }
    
    func asset(_ icon: AssetIcon) -> Image {
        switch icon {
        case .house: house
        case .apartment: buildings
        case .land: Image(systemName: "tree")
        case .garage: Image(systemName: "door.garage.closed")
        case .car: car
        case .scooter: Image(systemName: "scooter")
        case .bicycle: Image(systemName: "bicycle")
        case .boat: Image(systemName: "sailboat")
        case .bank: bank
        case .interest: percent
        case .cash: banknote
        case .card: card
        case .stocks: trendLine
        case .crypto: Image(systemName: "bitcoinsign.circle")
        case .store: Image(systemName: "storefront")
        case .briefcase: briefcase
        case .jewelry: Image(systemName: "crown")
        case .watch: Image(systemName: "watch.analog")
        case .art: Image(systemName: "photo.artframe")
        case .computer: laptop
        case .camera: camera
        case .furniture: Image(systemName: "sofa")
        case .box: box
        }
    }
    
    func benefit(_ benefit: PremiumBenefit) -> Image {
        switch benefit {
        case .payments: Image(systemName: "infinity")
        case .reminders: Image(systemName: "bell.badge")
        case .trends: trendLine
        case .compare: barChart
        case .widgets: Image(systemName: "rectangle.3.group")
        case .export: table
        case .appIcon: Image(systemName: "moon.circle")
        case .scans: Image(systemName: "doc.text.viewfinder")
        }
    }
    
    func orbit(_ item: PremiumOrbitItem) -> Image {
        switch item {
        case .movies: film
        case .home: Image(systemName: "house.fill")
        case .music: Image(systemName: "music.note")
        case .electricity: Image(systemName: "bolt.fill")
        case .games: Image(systemName: "gamecontroller.fill")
        case .internet: wifi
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
