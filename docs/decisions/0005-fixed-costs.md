# 0005: Fixed costs

Status: Accepted, 2026-12-25

## Problem

A fixed cost repeats each month from a start date to an end date. MoneyNote writes every future month as a real expense. The export has 576 future rows, up to December 2050. This makes exports and totals wrong.

## Decision

- Store one fixed cost record: category, amount, memo, day of the month, start, optional end, and who pays.
- Create the expense only when its day arrives, when either app opens. Create all missed months.
- Never store a future expense. Reports can show future months as a forecast.
- Make the expense id from the fixed cost id and the month. When both phones create it, they write the same record, not two.
- Before you create an expense, check for that id, also in deleted expenses. Do not write over a changed or deleted one.
- An offline phone cannot always see that the expense exists. CloudKit refuses the late second create, because the record name exists. The app then keeps the server record, unless the user edited the local one.
- If the month is too short, use its last day.
- Optional setting for each fixed cost: move a weekend date to Monday. Most of the old fixed costs did this.
- A price change starts from a chosen month. Past expenses do not change.
- Stop a fixed cost with an end date. Do not delete its past expenses.

## MoneyNote import

- Past fixed rows become normal expenses that keep the link to the fixed cost. A row of a fixed cost that ended long ago keeps the mark, but the import creates no fixed cost for it.
- A series with future rows, or with a last row in the last 31 days, becomes a fixed cost. It creates new expenses only after the import day.
- If the last row is in the last month of the file and more than a year away, the fixed cost has no end. Otherwise it ends with its last row.
- A newer file updates the price and end of an imported fixed cost, unless the user edited or deleted it in this app.

## Bills with a different amount each month

Water and electricity are in almost every month of the old data, but the amount changes. For these, set the fixed cost amount to "ask me". On its day, the app shows the bill as waiting, with the last amount as a hint.
