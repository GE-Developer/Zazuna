//
//  SampleDataBuilder.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData
import Foundation

@MainActor
final class SampleDataBuilder {
    private var random = SampleRandom(seed: 20_261_128)
    private var salaryRecords: [(entity: SpendEntity, day: Date, monthsAgo: Int)] = []
    private var paymentCount = 0
    private var recordCount = 0
    
    private lazy var categories: [String: CategoryEntity] = {
        let rows = (try? context.fetch(NSFetchRequest<CategoryEntity>(entityName: "CategoryEntity"))) ?? []
        return Dictionary(rows.compactMap { row in row.preset.map { ($0, row) } }) { first, _ in first }
    }()
    
    private let context: NSManagedObjectContext
    private let today: Date
    private let calendar = Calendar.zazuna
    private let months = 13
    private let usd = "USD"
    private let eur = "EUR"
    private let eurRate = Decimal(string: "1.08") ?? 1
    
    init(context: NSManagedObjectContext, today: Date) {
        self.context = context
        self.today = calendar.startOfDay(for: today)
    }
    
    func build() {
        buildPayments()
        buildSpends()
        buildIncomes()
        buildAssets()
        buildGoals()
    }
    
    private func buildPayments() {
        let start = date(months, 1)
        
        subscription("Netflix", "15.49", day: 12, logo: "netflix", category: "entertainment", created: start)
        subscription("Spotify", "11.99", day: 3, logo: "spotify", category: "entertainment", created: start)
        subscription("YouTube Premium", "13.99", day: 20, logo: "youtube", category: "entertainment", created: start)
        subscription("Notion Plus", "10", day: 8, logo: "notion", category: "productivity", created: start)
        subscription("Claude Pro", "20", day: 14, logo: "claude", category: "productivity", first: date(6, 14), created: date(6, 1))
        subscription("Dropbox Plus", "11.99", day: 25, logo: "dropbox", category: "cloud", created: start)
        subscription("Strava", "11.99", day: 17, logo: "strava", category: "fitness", first: date(9, 17), created: date(9, 1))
        subscription("The New York Times", "25", day: 6, logo: "newyorktimes", category: "lifestyle", created: start)
        subscription("Duolingo Super", "83.99", day: 14, logo: "duolingo", category: "lifestyle", cycle: .yearly, first: date(10, 14), created: date(10, 1))
        subscription("Headspace", "69.99", day: 2, logo: "headspace", category: "fitness", cycle: .yearly, first: date(7, 2), created: date(7, 1))
        subscription("Gym Membership", "39.99", day: 5, logo: nil, category: "fitness", created: start)
        
        var hbo = makePayment("HBO Max", "16.99", kind: .subscription, day: 9, category: "entertainment", created: start)
        hbo.icon = .logo("hbomax")
        brand(of: &hbo, logo: "hbomax")
        hbo.isArchived = true
        hbo.pauses = [PausePeriod(start: date(2, 9))]
        save(hbo, category: "entertainment")
        
        bill("Rent", "2150", day: 1, preset: .rent, category: "housing", created: start)
        bill("Electricity", "86", day: 18, preset: .electricity, category: "utilities", created: start)
        bill("Internet", "65", day: 10, preset: .internet, category: "communication", created: start)
        bill("Phone Plan", "45", day: 22, preset: .mobile, category: "communication", created: start)
        bill("Health Insurance", "280", day: 1, preset: .healthInsurance, category: "insurance", created: start)
        bill("Car Insurance", "630", day: 15, preset: .carInsurance, category: "insurance", cycle: .semiannual, first: date(11, 15), created: start)
        
        var loan = makePayment("Student Loan", "310", kind: .expense, day: 28, category: "loans", created: start)
        loan.icon = .expense(.loan)
        loan.lastBillDate = calendar.date(byAdding: .month, value: 19, to: date(0, 28))
        save(loan, category: "loans")
    }
    
    private func buildSpends() {
        let patterns: [(category: String, count: ClosedRange<Int>, amount: ClosedRange<Int>, notes: [String])] = [
            ("groceries", 6...9, 24...185, ["Trader Joe's", "Whole Foods", "Costco run", "Farmers market", "", ""]),
            ("dining", 5...8, 9...96, ["Lunch with Sam", "Sushi night", "Coffee", "Pizza Friday", "Brunch", "Tacos", ""]),
            ("rides", 3...6, 7...58, ["Uber", "Lyft to the airport", "Parking", "Subway card", ""]),
            ("purchases", 1...3, 22...260, ["Running shoes", "Headphones", "Books", "Amazon order", "Desk lamp", "Rain jacket"]),
            ("leisure", 1...3, 15...140, ["Concert tickets", "Movie night", "Bowling", "Museum", "Climbing gym"]),
            ("household", 1...2, 14...120, ["Cleaning supplies", "IKEA", "Plants", "Hardware store"]),
            ("wellness", 1...2, 10...90, ["Pharmacy", "Massage", "Dentist copay", "Vitamins"]),
            ("gifts", 0...1, 30...150, ["Mom's birthday", "Wedding gift", "Housewarming gift"])
        ]
        
        for monthsAgo in 0...months {
            for pattern in patterns {
                for _ in 0..<random.int(in: pattern.count) {
                    let note = pattern.notes[random.int(in: 0...(pattern.notes.count - 1))]
                    spend(amount: random.money(in: pattern.amount), day: randomDay(monthsAgo), category: pattern.category, note: note)
                }
            }
        }
        
        let trip = 4
        spend(amount: 48, code: eur, day: date(trip, 11), category: "dining", note: "Trattoria in Rome")
        spend(amount: 39, code: eur, day: date(trip, 12), category: "rides", note: "Train to Florence")
        spend(amount: 29, code: eur, day: date(trip, 13), category: "leisure", note: "Uffizi tickets")
        spend(amount: Decimal(string: "7.5") ?? 7, code: eur, day: date(trip, 13), category: "dining", note: "Gelato")
        spend(amount: 186, code: eur, day: date(trip, 14), category: "purchases", note: "Leather bag")
        
        let december = monthsAgo(ofMonth: 12)
        for (amount, note) in [(Decimal(120), "Gift for Dad"), (85, "Secret Santa"), (64, "Gifts for nephews")] {
            spend(amount: amount, day: date(december, 18), category: "gifts", note: note)
        }
    }
    
    private func buildIncomes() {
        var salary = IncomePlan(name: "Salary", amount: 6_800, currencyCode: usd, firstDate: date(months, 25))
        salary.categoryID = categories["salary"]?.id
        salary.sortOrder = 1
        salary.createdAt = date(months, 1)
        let salaryEntity = save(salary, category: "salary")
        
        var parking = IncomePlan(name: "Parking Spot Rent", amount: 150, currencyCode: usd, firstDate: date(months, 1))
        parking.sortOrder = 2
        parking.createdAt = date(months, 1)
        let parkingEntity = save(parking, category: "sideJob")
        
        var freelance = IncomePlan(name: "Freelance Design", amount: nil, currencyCode: usd, firstDate: date(months, 10))
        freelance.sortOrder = 3
        freelance.createdAt = date(months, 1)
        let freelanceEntity = save(freelance, category: "sideJob")
        
        var etsy = IncomePlan(name: "Etsy Shop", amount: 220, currencyCode: usd, firstDate: date(months, 15))
        etsy.sortOrder = 4
        etsy.isArchived = true
        etsy.pauses = [PausePeriod(start: date(3, 1))]
        etsy.createdAt = date(months, 1)
        let etsyEntity = save(etsy, category: "sales")
        
        for monthsAgo in 0...months {
            let payday = date(monthsAgo, 25)
            if let record = income(6_800, day: payday, category: "salary", note: "Salary", plan: salaryEntity, planDay: payday, planAmount: 6_800) {
                salaryRecords.append((record, payday, monthsAgo))
            }
            
            income(150, day: date(monthsAgo, 1), category: "sideJob", note: "Parking Spot Rent", plan: parkingEntity, planDay: date(monthsAgo, 1), planAmount: 150)
            
            if monthsAgo > 0, random.int(in: 0...9) < 7 {
                let day = date(monthsAgo, 10)
                income(random.money(in: 650...1_450), day: day, category: "sideJob", note: "Freelance Design", plan: freelanceEntity, planDay: day, planAmount: nil)
            }
            
            if monthsAgo > 3 {
                let day = date(monthsAgo, 15)
                income(220, day: day, category: "sales", note: "Etsy Shop", plan: etsyEntity, planDay: day, planAmount: 220)
            }
            
            income(random.money(in: 18...46), day: randomDay(monthsAgo), category: "cashback", note: "Card cashback")
            income(random.money(in: 58...74), day: date(monthsAgo, 28), category: "interest", note: "Savings interest")
        }
        
        income(2_500, day: date(monthsAgo(ofMonth: 12), 20), category: "bonus", note: "Year-end bonus")
        income(1_240, day: date(monthsAgo(ofMonth: 4), 16), category: "refunds", note: "Tax refund")
        income(300, day: date(6, 7), category: "sales", note: "Sold my old bike")
        income(200, day: date(8, 3), category: "presents", note: "Birthday gift from Grandma")
    }
    
    private func buildAssets() {
        let home = asset("Home", "420000", category: .realEstate, note: "2-bedroom apartment")
        let car = asset("Tesla Model 3", "27500", category: .vehicles, note: "2021")
        let savings = asset("High-Yield Savings", "18400", category: .deposits, note: "4.3% APY")
        let funds = asset("Index Funds", "46200", category: .securities, note: "S&P 500 ETF")
        _ = asset("Bitcoin", "9800", category: .crypto, note: "")
        _ = asset("Euro Cash", "1200", code: eur, category: .cash, note: "Left from the trip", created: date(4, 15))
        
        for monthsAgo in 0...11 {
            entry(home, .expense, .maintenance, 350, day: date(monthsAgo, 3), note: "HOA fees")
            entry(car, .expense, .fuel, random.money(in: 38...72), day: date(monthsAgo, 16), note: "Supercharger")
            entry(savings, .income, .interest, random.money(in: 58...74), day: date(monthsAgo, 28), note: "")
            
            if monthsAgo % 3 == 1 {
                entry(funds, .income, .dividends, random.money(in: 180...240), day: date(monthsAgo, 20), note: "Quarterly dividend")
            }
        }
        
        entry(home, .expense, .taxes, 3_200, day: date(monthsAgo(ofMonth: 4), 10), note: "Property tax")
        entry(home, .expense, .repairs, 1_150, day: date(5, 21), note: "New water heater")
        entry(car, .expense, .service, 240, day: date(2, 8), note: "Tire rotation")
        entry(car, .expense, .wash, 25, day: date(1, 12), note: "")
    }
    
    private func buildGoals() {
        let japan = goal("Trip to Japan", icon: .trip, target: "6000", deadline: calendar.date(byAdding: .month, value: 5, to: date(0, 1)), created: date(9, 1))
        let fund = goal("Emergency Fund", icon: .shield, target: "15000", deadline: nil, created: date(10, 1))
        let macbook = goal("New MacBook Pro", icon: .laptop, target: "2499", deadline: calendar.date(byAdding: .month, value: 2, to: date(0, 1)), created: date(6, 1))
        let bike = goal("Road Bike", icon: .star, target: "1800", deadline: nil, created: date(11, 1), completed: date(3, 20))
        
        move(japan, .deposit, 1_000, day: date(9, 2), note: "Started saving")
        move(fund, .deposit, 6_000, day: date(10, 2), note: "Moved from checking")
        move(fund, .deposit, 500, day: date(4, 30), note: "")
        move(fund, .withdrawal, 900, day: date(2, 14), note: "Car repair")
        
        for (index, amount) in [Decimal(800), 600, 700, 400].enumerated() {
            move(macbook, .deposit, amount, day: date(5 - index, 5), note: "")
        }
        
        for (index, amount) in [Decimal(600), 600, 600].enumerated() {
            move(bike, .deposit, amount, day: date(10 - index * 2, 6), note: "")
        }
        
        for record in salaryRecords where record.monthsAgo <= 8 {
            part(japan, 400, of: record.entity, day: record.day)
            part(fund, 300, of: record.entity, day: record.day)
        }
        
        if let salary = (try? context.fetch(NSFetchRequest<IncomePlanEntity>(entityName: "IncomePlanEntity")))?.first(where: { $0.name == "Salary" }),
           let japanID = japan.id, let fundID = fund.id {
            salary.goalSplits = "\(japanID.uuidString)=400;\(fundID.uuidString)=300"
        }
    }
    
    private func subscription(
        _ name: String,
        _ amount: String,
        day: Int,
        logo: String?,
        category: String,
        cycle: BillingCycle = .monthly,
        first: Date? = nil,
        created: Date
    ) {
        var payment = makePayment(name, amount, kind: .subscription, day: day, category: category, created: created)
        payment.cycle = cycle
        payment.firstBillDate = first ?? payment.firstBillDate
        payment.icon = logo.map { PaymentIcon.logo($0) } ?? .letter
        brand(of: &payment, logo: logo)
        save(payment, category: category)
    }
    
    private func bill(
        _ name: String,
        _ amount: String,
        day: Int,
        preset: ExpensePreset,
        category: String,
        cycle: BillingCycle = .monthly,
        first: Date? = nil,
        created: Date
    ) {
        var payment = makePayment(name, amount, kind: .expense, day: day, category: category, created: created)
        payment.cycle = cycle
        payment.firstBillDate = first ?? payment.firstBillDate
        payment.icon = .expense(preset)
        save(payment, category: category)
    }
    
    private func brand(of payment: inout Payment, logo: String?) {
        guard let service = ServiceCatalog.shared.services.first(where: { $0.logo == logo && logo != nil }) else { return }
        
        payment.colorHex = service.colorHex
        payment.website = service.website
    }
    
    private func makePayment(_ name: String, _ amount: String, kind: PaymentKind, day: Int, category: String, created: Date) -> Payment {
        var payment = Payment(name: name, amount: Decimal(string: amount), currencyCode: usd, firstBillDate: date(months, day))
        payment.kind = kind
        payment.createdAt = created.addingTimeInterval(TimeInterval(paymentCount * 60))
        paymentCount += 1
        return payment
    }
    
    private func save(_ payment: Payment, category: String) {
        let entity = PaymentEntity(context: context)
        entity.update(from: payment, category: categories[category])
        entity.sortOrder = Int32(paymentCount)
    }
    
    @discardableResult
    private func save(_ plan: IncomePlan, category: String) -> IncomePlanEntity {
        var plan = plan
        plan.categoryID = categories[category]?.id
        let entity = IncomePlanEntity(context: context)
        entity.update(from: plan, category: categories[category])
        return entity
    }
    
    private func spend(amount: Decimal, code: String? = nil, day: Date, category: String, note: String) {
        guard day <= today else { return }
        
        let code = code ?? usd
        let base = code == usd ? amount : amount * eurRate
        let spend = Spend(amount: amount, currencyCode: code, baseAmount: base, baseCode: usd, day: day, note: note, createdAt: day.addingTimeInterval(TimeInterval(nextRecord())))
        SpendEntity(context: context).update(from: spend, category: categories[category], plan: nil)
    }
    
    @discardableResult
    private func income(
        _ amount: Decimal,
        day: Date,
        category: String,
        note: String,
        plan: IncomePlanEntity? = nil,
        planDay: Date? = nil,
        planAmount: Decimal? = nil
    ) -> SpendEntity? {
        guard day <= today else { return nil }
        
        let entity = SpendEntity(context: context)
        
        let spend = Spend(
            kind: .income,
            amount: amount,
            currencyCode: usd,
            baseAmount: amount,
            baseCode: usd,
            day: day,
            note: note,
            planDay: planDay.map(calendar.dayString(from:)),
            planAmount: planAmount,
            createdAt: day.addingTimeInterval(TimeInterval(nextRecord()))
        )
        
        entity.update(from: spend, category: categories[category], plan: plan)
        return entity
    }
    
    private func nextRecord() -> Int {
        recordCount += 1
        return recordCount
    }
    
    private func asset(_ name: String, _ amount: String, code: String? = nil, category: AssetCategory, note: String, created: Date? = nil) -> AssetEntity {
        let createdAt = (created ?? date(months, 1)).addingTimeInterval(TimeInterval(nextRecord()))
        let asset = Asset(name: name, amount: Decimal(string: amount) ?? 0, currencyCode: code ?? usd, category: category, note: note, createdAt: createdAt)
        let entity = AssetEntity(context: context)
        entity.update(from: asset)
        return entity
    }
    
    private func entry(_ asset: AssetEntity, _ kind: AssetEntryKind, _ category: AssetEntryCategory, _ amount: Decimal, day: Date, note: String) {
        guard day <= today, let assetID = asset.id else { return }
        
        let entry = AssetEntry(
            assetID: assetID,
            kind: kind,
            category: category,
            amount: amount,
            currencyCode: usd,
            assetAmount: amount,
            assetCode: usd,
            day: day,
            note: note,
            createdAt: day
        )
        AssetEntryEntity(context: context).update(from: entry, asset: asset)
    }
    
    private func goal(_ name: String, icon: GoalIcon, target: String, deadline: Date?, created: Date, completed: Date? = nil) -> GoalEntity {
        let goal = Goal(
            name: name,
            icon: icon,
            currencyCode: usd,
            target: Decimal(string: target),
            deadline: deadline,
            completedAt: completed,
            createdAt: created
        )
        let entity = GoalEntity(context: context)
        entity.update(from: goal)
        return entity
    }
    
    private func move(_ goal: GoalEntity, _ kind: GoalMoveKind, _ amount: Decimal, day: Date, note: String) {
        guard day <= today, let goalID = goal.id else { return }
        
        let move = GoalMove(goalID: goalID, kind: kind, amount: amount, currencyCode: usd, goalAmount: amount, goalCode: usd, day: day, note: note, createdAt: day)
        GoalMoveEntity(context: context).update(from: move, goal: goal)
    }
    
    private func part(_ goal: GoalEntity, _ amount: Decimal, of income: SpendEntity, day: Date) {
        guard let goalID = goal.id else { return }
        
        let move = GoalMove(goalID: goalID, incomeID: income.id, amount: amount, currencyCode: usd, goalAmount: amount, goalCode: usd, day: day, createdAt: day)
        let entity = GoalMoveEntity(context: context)
        entity.update(from: move, goal: goal)
        entity.income = income
    }
    
    private func date(_ monthsAgo: Int, _ day: Int) -> Date {
        let month = calendar.date(byAdding: .month, value: -monthsAgo, to: calendar.dateInterval(of: .month, for: today)?.start ?? today) ?? today
        let length = calendar.range(of: .day, in: .month, for: month)?.count ?? 28
        return calendar.date(byAdding: .day, value: min(day, length) - 1, to: month) ?? month
    }
    
    private func randomDay(_ monthsAgo: Int) -> Date {
        let last = monthsAgo == 0 ? calendar.component(.day, from: today) : 28
        return date(monthsAgo, random.int(in: 1...max(last, 1)))
    }
    
    private func monthsAgo(ofMonth month: Int) -> Int {
        let current = calendar.component(.month, from: today)
        return (current - month + 12) % 12
    }
}
