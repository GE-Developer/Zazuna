<h1 align="center">Zazuna</h1>

<p align="center">
  <b>Subscriptions, bills, income, goals, debts and assets in one calm app.</b><br>
  With an assistant that answers from your own records.
</p>

<p align="center">
  <a href="https://apps.apple.com/app/id6840600334"><img alt="Download on the App Store" src="https://img.shields.io/badge/App%20Store-Download-0D96F6?style=for-the-badge&logo=appstore&logoColor=white"></a>
</p>

<p align="center">
  <img alt="iOS 18+" src="https://img.shields.io/badge/iOS-18%2B-000000?logo=apple&logoColor=white">
  <img alt="iPhone and iPad" src="https://img.shields.io/badge/iPhone%20%26%20iPad-native-F0A05A">
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white">
  <img alt="SwiftUI" src="https://img.shields.io/badge/SwiftUI-native-0A84FF">
  <img alt="57 languages" src="https://img.shields.io/badge/languages-57-B25F1B">
  <img alt="No ads, no tracking" src="https://img.shields.io/badge/privacy-no%20ads%2C%20no%20tracking-2E7D32">
</p>

## Why Zazuna

- **Everything in one place.** Subscriptions, essential bills, everyday spending, income, savings goals, debts and assets, with totals in your own currency.
- **On all your devices.** Sign in with Apple or email, and your records appear on every iPhone and iPad you use. The app works offline and catches up later.
- **Yours.** No ads, no tracking, no selling of data. Delete your records or the whole account in the app at any time.
- **Calm and native.** Built with SwiftUI, Liquid Glass and a warm living background.

## Features

### Expenses
- Subscriptions and essential bills like rent, utilities, loans and insurance, each with its own amount, currency and billing cycle, from daily to yearly.
- See what they cost per day, week, month or year, what is still to pay this month and what has already been charged.
- Pause a payment, give it an end date, or mark a charge with the amount that was actually paid.
- When a price changes, choose whether the new price starts today or replaces the whole history.
- One-time expenses with categories and notes. Repeat any of them today with a swipe.

### Income and goals
- Regular income such as salary: mark it as received with one tap, skip a payment or pause it. One-time income with categories and notes.
- Set aside part of any income for a goal, once or every time the income arrives.
- Add a deadline and Zazuna shows how much to put away each month.

### Assets and debts
- Real estate, vehicles, deposits, cash, securities, crypto, business and valuables, each in its own currency and with its own journal of income and expenses.
- What you owe and what is owed to you, with repayments and due dates.

### Trends and balance
- Income and expenses by month for the period you choose, broken down by category.
- An optional balance: enter how much you have once, and every record moves it.

### Assistant, receipts and import
- Ask about your money in your own words, get a review of the month, add or change records with a sentence. Nothing is saved until you confirm it.
- Snap a receipt and the expense fills itself in.
- Bring your history from bank statements, spreadsheets and screenshots, and check every line before adding it.
- These features run on the OpenAI API and only after you allow it.

### And more
- 155 currencies, converted with exchange rates that update up to twice a day. Offline, the last saved rates are used.
- Widgets for the Home Screen, the Lock Screen and Control Center.
- Search and sorting, light and dark themes, an accent colour of your choice.
- 57 languages, right-to-left included.

## Free, Premium and Ultra

| | Free | Premium and Ultra |
|---|:---:|:---:|
| Subscriptions and bills | 2 | Unlimited |
| One-time expenses and all income | Unlimited | Unlimited |
| Assets | 1 | Unlimited |
| Goals | 1 | Unlimited |
| Debts | 1 | Unlimited |
| Trends | Last 6 months | All time |
| Assistant, receipt scanning and import | | ✓ |
| Payment reminders, on the day or 1, 3 or 7 days before | | ✓ |
| Widgets and the Control Center button | | ✓ |
| Comparison with the previous month | | ✓ |
| CSV export for Excel, Numbers and Google Sheets | | ✓ |
| Dark app icon | | ✓ |

Ultra adds Family Sharing for up to five people and higher limits for the assistant, receipts and import. Premium comes monthly, yearly or as a one-time purchase, Ultra monthly or yearly.

## Privacy

Your account and records are stored on a server in Ireland so that they can sync between your devices. There is no advertising and no analytics SDK. Data goes to OpenAI only when you use the assistant, receipt scanning or import, and only after you give permission, which you can take back in Settings.

Read the [privacy policy](https://ge-developer.github.io/Zazuna/privacy.html).

## Under the hood

- SwiftUI and Swift 6 with strict concurrency, MVVM with `@Observable` view models.
- Core Data on the device, record-by-record sync with a Supabase backend.
- Supabase Edge Functions in TypeScript between the app and OpenAI.
- WidgetKit, App Intents, Swift Charts, VisionKit and local notifications.
- Packages: supabase-swift and RevenueCat.
- One String Catalog with 57 languages.
- More than 2,000 unit tests written with Swift Testing.

```
iOS/       Xcode project: the app, the widget extension and the tests
docs/      the privacy policy page, published with GitHub Pages
Scripts/   maintenance scripts
Notes/     project notes, encrypted
```

To build, open `iOS/Zazuna.xcodeproj` in Xcode and run the Zazuna scheme. The app needs iOS 18 or later.

## Developer

Made by [GE-Developer](https://ge-developer.tilda.ws). Ideas and feedback are always welcome.
