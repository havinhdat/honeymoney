# Requirements

Status: agreed with the owner on 2026-12-25. Items marked **Proposed** come from the data and are not confirmed.

## What the old data shows

Source: a MoneyNote export, January 2021 to December 2026, about 8,000 expenses. The file is private. Do not commit it or its amounts.

| Finding | Effect on the app |
|---------|-------------------|
| 4 to 5 entries on a normal day | Fast entry is the most important feature |
| 92% of manual entries have 2 or 3 digits in thousands | The thousands rule saves 3 taps each time |
| 11% are not a multiple of 1,000 | The decimal key must work |
| 85% have no memo | Memo is optional. Its field is always visible under the amount, and it adds no step to the main flow |
| 26 categories. The 8 most used in the last 60 days cover 79% of entries. With the amount as a hint, 87%. | Show 8 suggested categories first |
| The best single guess is correct only 36% of the time | Never pick the category without the user |
| One category is more than half of the month in 11 of 73 months | Major flag, see [0004](decisions/0004-major-expenses.md) |
| 576 future rows, up to 2050 | See [0005](decisions/0005-fixed-costs.md) |
| A fixed cost has "(ended)" in its memo | An end date is necessary |
| Water and electricity repeat with a new amount each month | "Ask me" bills, see [0005](decisions/0005-fixed-costs.md) |
| Gaps of up to 25 days, and entries named "backfill" | Easy entry for past days. **Proposed:** a daily reminder. |
| No currency or person data | Trips are one large entry in VND. Reports by person start with this app. |

## 1. Enter an expense

The app opens on this screen with the number pad ready.

1. Type the amount.
2. Tap a category. This saves the expense.

The four main screens stay reachable above the keyboard, because the user sometimes opens the app only to read a report.

The order of the categories does not change while the user types, because a moved button can save to the wrong category. A border marks the categories that are likely for the amount.

There is no Save button. A normal expense needs 3 or 4 taps. After the save, the app shows Undo and is ready for the next one.

- Date, person, currency, memo and Major have defaults. Each is one tap away and never blocks a save.
- The date stays on the chosen day while the user enters several past expenses. It goes back to today when the app opens again.
- Both phones show the real name of each person, never "Me" or "Partner". The Add screen asks for the names until both are set, and this never blocks a save.
- `paidBy` is the owner of the phone by default. One tap changes it to the other person. `enteredBy` is always the owner of the phone.
- Categories can be added, renamed, sorted, given an icon and color, and archived. An archived category stays in old expenses.
- Money rules: [0003](decisions/0003-money-and-exchange-rates.md).

## 2. Fixed costs

See [0005](decisions/0005-fixed-costs.md).

## 3. Reports

All reports have the Everyday and All views from [0004](decisions/0004-major-expenses.md), and a filter by person.

Reports has two views:

| View | Content |
|------|---------|
| Overview | One month or one year: total, comparison, categories and people |
| Trend | A bar chart over time, for all or for chosen categories. Below it, the categories of the selected bar. |

The trend has its own time range, so it is not in Overview. If it were, a change from month to year would not change it.

| Report | Content |
|--------|---------|
| Compare | This month and last month, this month and the same month last year. Always the whole month or year. |
| Categories | Pie for a month or a year. The largest 6 and "Other", with an icon on each large part. A tap shows the name, amount and share. A sorted list below has exact values. |
| Category page | The bar chart of one category. Below it, the expenses of the selected bar. |
| People | Amount paid by each person |
| Calendar | Total for each day. Tap a day for its list. |

Bar charts show 6 months, 1 year, 5 years or all time. 6 months and 1 year have a bar for each month, and arrows go to earlier months. 5 years and all time have a bar for each year, because 60 or more month bars are too thin to tap. **Show months** opens January to December of the selected year. A tap selects a bar, and a second tap clears it.

**Proposed**

- Fixed and variable costs for each month
- Largest changes: the 3 categories that moved most from their 6-month average
- A limit for a category, with the amount that is left

## 4. Sync

See [0001](decisions/0001-data-sync.md). A new install finds the shared data or the latest backup, see [0007](decisions/0007-start-and-recovery.md).

## 5. Import and export

- Export a full backup to JSON. Use the system share sheet. There is no separate export of expenses, categories or fixed costs. Sync is not a backup, because a delete goes to both phones.
- The app makes a full backup in iCloud Drive each day that the data changed, see [0006](decisions/0006-automatic-backup.md). It starts with sync, after the membership is active.
- Export a file that MoneyNote can restore, so that the owner can go back to MoneyNote. This file has no person, Major flag or original currency. The owner imported three such files in MoneyNote on a Mac on 2026-12-26, one with the full history.
- MoneyNote has two CSV files. The report has one line for each expense, and MoneyNote cannot import it. The backup has five tables: expenses, categories, fixed costs, books and budgets. The export uses the backup layout. The import reads the report.
- MoneyNote has no bill that asks for an amount, so the export writes such a fixed cost as ended. It leaves out a fixed cost that has no expense yet.
- Import the MoneyNote CSV. Skip rows with a future date and make fixed cost records from them. Imported expenses have no person.
- A newer file can be imported again, so that MoneyNote can stay in use. It adds new rows and updates changed fixed costs. It deletes an imported expense that is not in the new file. It never changes or deletes an expense that the user edited in this app.

## 6. Updates

See [0002](decisions/0002-app-updates.md).

## 7. Design

- iOS 27 or later. Both phones run it.
- System components, so that the app gets a new iOS design without a rewrite. See `.claude/rules/ios-design.md`.
- Swipe to delete or edit, swipe between months, pull down to close a sheet, touch a chart to read a value.

## Not in scope

Income, bank connection, receipt scan, debt between the two people, Android, iPad and the App Store.

## Milestones

| Step | State |
|------|-------|
| 1. Xcode project, domain types, money rules with tests | Done |
| 2. Entry screen and expense list | Done |
| 3. CloudKit sync and sharing with the partner. Do the checks in 0001 before daily use. | Built and tested with a simulated iCloud. Off until the owner has the membership, see section 4 of [setup.md](setup.md) |
| 4. MoneyNote import, export and backup | Done |
| 5. Categories and fixed costs | Done |
| 6. Reports and calendar | Done |
| 7. Foreign currency | Done |
| 8. TestFlight and daily use | Not started. Comes after milestone 3. |
| 9. Automatic backup to iCloud Drive | Built and tested with a local folder. Off until the owner has the membership. Do the checks in 0006. |

The list shows "Entered by both?" when each person entered an expense with the same day and amount.

## Open questions

- MoneyNote has a category "Nothing" with 12 entries. The import puts them in "Others" for now.

None of the proposed items is planned now.
