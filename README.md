<p align="center">
  <img src="docs/images/icon.png" width="112" alt="Honey Money icon, a flat yellow and black bee">
</p>

<h1 align="center">Honey Money</h1>

<p align="center">A private iPhone app for couples to track what they spend.</p>

<p align="center">
  <img src="docs/images/entry.png" width="23%" alt="New expense screen with 85 typed, and Lunch and Transportation marked as likely categories">
  <img src="docs/images/expenses.png" width="23%" alt="List of today's expenses with the category, the person who paid and the amount">
  <img src="docs/images/overview.png" width="23%" alt="Monthly report with the total, two comparisons and a pie chart of categories">
  <img src="docs/images/trend.png" width="23%" alt="Bar chart of spending for each month of 2026">
</p>

<p align="center"><sub>The names and amounts in these screenshots are invented.</sub></p>

To add an expense, type the amount and tap a category. That tap saves it. The app opens with the number pad ready, and `85` means 85,000 VND, so a normal lunch takes three taps.

## Features

- **Who paid.** Each new expense records who paid, and reports can show one person or both.
- **Other currencies.** Type the price in yen or dollars. The app gets the daily rate, and you can change it. The rate stays with the expense, so old totals do not move.
- **Fixed costs.** Rent, internet and subscriptions add themselves each month. For a bill that changes, such as electricity, the app asks for the amount.
- **Major expenses.** Reports leave out a large purchase, from 10 million VND, so that it does not hide normal spending. They always show how much is hidden, and one tap puts it back.
- **Reports.** Compare a month with the previous one or with last year. Tap a bar or a pie slice to see what is in it.
- **Calendar and search.** The calendar shows the total of each day. Search works without Vietnamese accents: `dien` finds `điện`.
- **Your own categories.** Rename, sort, color and archive them.
- **Backup.** Export all data to one file and restore it later. With iCloud on, the app also saves a backup in iCloud Drive each day that something changed. The app also imports a MoneyNote report and exports a file that MoneyNote can restore.

## Status

The app works on one iPhone. **It does not sync yet**, so the data is only on that phone.

Sync between two iPhones through iCloud and a daily backup to iCloud Drive are built. They work with a [simulated iCloud](docs/two-phone-test.md), and start when the project has an Apple Developer membership. After that, TestFlight will install updates without a cable. The app is for two people and will not be in the App Store. The [milestones](docs/requirements.md#milestones) show what is done.

## Privacy

There is no account, no advertising and no analytics. Expenses stay in a file on the phone. The app connects to one service, [Frankfurter](https://frankfurter.dev), to get exchange rates. It sends the currency and the date, never an amount.

## Run it

You need a Mac with Xcode 27. The app needs iOS 27.

1. Open `HoneyMoney/HoneyMoney.xcodeproj` in Xcode.
2. Select an iPhone simulator, such as **iPhone 17**.
3. Press **Cmd+R**.

[docs/setup.md](docs/setup.md) has the steps for a real iPhone. To see the app with invented expenses, add `-sample-data` in **Product > Scheme > Edit Scheme > Run > Arguments**.

## Code

The app uses SwiftUI, Swift Charts and Swift 6, with no third-party packages.

| Path | Content |
|------|---------|
| [`HoneyMoney/HoneyMoney/Features`](HoneyMoney/HoneyMoney/Features) | Screens |
| [`HoneyMoney/HoneyMoney/Domain`](HoneyMoney/HoneyMoney/Domain) | Expense types and calculations |
| [`HoneyMoney/HoneyMoney/Data`](HoneyMoney/HoneyMoney/Data) | Storage, import, export and exchange rates |
| [`docs/requirements.md`](docs/requirements.md) | What the app does and why |
| [`docs/decisions`](docs/decisions) | Decisions, with the options that were not chosen |
| [`CLAUDE.md`](CLAUDE.md) | Rules and commands for work on the code |
