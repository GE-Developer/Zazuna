<h1 align="center">Zazuna</h1>

<p align="center">
  <b>Subscriptions, bills, income, goals and assets in one calm app.</b><br>
  Everything stays on your iPhone.
</p>

<p align="center">
  <a href="https://apps.apple.com/app/id6840600334"><img alt="Download on the App Store" src="https://img.shields.io/badge/App%20Store-Download-0D96F6?style=for-the-badge&logo=appstore&logoColor=white"></a>
</p>

<p align="center">
  <img alt="iOS 18+" src="https://img.shields.io/badge/iOS-18%2B-000000?logo=apple&logoColor=white">
  <img alt="iPhone and iPad" src="https://img.shields.io/badge/iPhone%20%26%20iPad-native-F0A05A">
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white">
  <img alt="SwiftUI" src="https://img.shields.io/badge/SwiftUI-100%25-0A84FF">
  <img alt="63 languages" src="https://img.shields.io/badge/languages-63-B25F1B">
  <img alt="Data not collected" src="https://img.shields.io/badge/privacy-data%20not%20collected-2E7D32">
</p>

## Why Zazuna

- **Everything in one place.** Subscriptions, essential bills, everyday spending, income, savings goals and assets, with totals in your own currency.
- **Private by design.** No account, no ads, no tracking. Your data never leaves the device.
- **Calm and native.** Built with SwiftUI, Liquid Glass and a warm living background, on iPhone and iPad.

## Features

### Expenses
- Subscriptions and essential bills like rent, utilities, loans and insurance, each with its own amount, currency and billing cycle, from daily to yearly.
- See what they cost per day, week, month or year, what is still to pay this month and what has already been charged.
- Pause a payment, give it an end date, or mark a charge with the amount that was actually paid.
- When a price changes, choose whether the new price starts today or replaces the whole history.
- One-time expenses with categories and notes. Repeat any of them today with a swipe.

### Income
- Regular income such as salary: mark it as received with one tap, skip a payment or pause it.
- One-time income with categories and notes.

### Goals
- Set aside part of any income for a goal, once or every time the income arrives.
- Add a deadline and Zazuna shows how much to put away each month.
- Top up a goal or take money out at any time. A goal can have its own currency.

### Assets
- Real estate, vehicles, deposits, cash, securities, crypto, business and valuables, each in its own currency.
- Every asset keeps its own journal of income and expenses, like rent and repairs, with a total for the last 12 months.

### Trends
- Income and expenses by month for the period you choose, broken down by category.

### And more
- 155 currencies, converted with exchange rates that update up to twice a day. Offline, the last saved rates are used.
- Widgets for the Home Screen, the Lock Screen and Control Center.
- Search and sorting, light and dark themes, an accent colour of your choice.
- 63 languages, right-to-left included.

## Free and Premium

| | Free | Premium |
|---|:---:|:---:|
| Subscriptions and bills | 2 | Unlimited |
| One-time expenses and all income | Unlimited | Unlimited |
| Assets | 1 | Unlimited |
| Goals | 1 | Unlimited |
| Trends | Last 6 months | All time |
| Payment reminders, on the day or 1, 3 or 7 days before | | ✓ |
| Widgets and the Control Center button | | ✓ |
| Comparison with the previous month | | ✓ |
| CSV export for Excel, Numbers and Google Sheets | | ✓ |
| Dark app icon | | ✓ |

Premium comes as a monthly subscription or as a one-time purchase.

## Privacy

Zazuna does not collect any data. Everything you enter stays on your device. The app goes online only to download exchange rates and, when you type a subscription name, to find its icon through Apple's iTunes Search API. Purchases are handled by Apple.

Read the [privacy policy](https://ge-developer.github.io/Zazuna/privacy.html).

## Under the hood

- SwiftUI and Swift 6 with strict concurrency, MVVM with `@Observable` view models.
- Core Data with versioned models, staged migrations and a backup before every migration.
- WidgetKit, App Intents, Swift Charts, StoreKit 2 and local notifications.
- One String Catalog with 63 languages.
- No third-party dependencies.
- 590 unit tests written with Swift Testing.

```
iOS/       Xcode project: the app, the widget extension and the tests
docs/      the privacy policy page, published with GitHub Pages
Scripts/   maintenance scripts
Notes/     project notes, encrypted
```

To build, open `iOS/Zazuna.xcodeproj` in Xcode and run the Zazuna scheme. The app needs iOS 18 or later.

## Developer

Made by [GE-Developer](https://ge-developer.tilda.ws). Ideas and feedback are always welcome.

---

### Коротко по-русски

**Zazuna** собирает в одном месте подписки, обязательные платежи, повседневные траты, доходы, цели и активы и показывает, сколько всё это стоит в вашей валюте. Данные хранятся только на вашем устройстве: без аккаунта, рекламы и слежки.

Бесплатно доступны два платежа, один актив, одна цель и динамика за полгода. Zazuna Premium снимает ограничения и добавляет напоминания о платежах, виджеты, динамику за всё время, сравнение с прошлым месяцем, экспорт в CSV и тёмную иконку.

iPhone и iPad, 155 валют, 63 языка, светлая и тёмная тема.
