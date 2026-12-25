# 0004: Major expenses

Status: Accepted, 2026-12-25

## Problem

A trip or a large repair hides all other categories in a chart. In the old data, one category is more than half of the month in 11 of 73 months.

## Options

| Option | Result |
|--------|--------|
| Hide a category by hand | Simple. But one large repair in Housing also hides the normal housing costs. |
| Flag by category | Fails for large items in normal categories, such as electronics. |
| **Flag by expense** | Hides only the large item. |

## Decision

- Each expense has a Major switch.
- It turns on by itself when the amount is 10,000,000 VND or more. The user can change the limit in Settings.
- It does **not** turn on by itself for the Holiday category or any other category.
- The user can always change the switch. After that, a change of the amount does not change it.
- Fixed costs are never major by default.
- Reports open in **Everyday**, which leaves out major expenses. One tap changes to **All**.
- The calendar, the 12-month trend and the comparisons also start in Everyday and show what they hide.
- Everyday always shows the hidden total, for example "2 major expenses hidden", with a link to the list. A total must never look complete when it is not.

With this rule on the old data, 11 months fall to 4, all in 2021 and 2022. About 6 expenses a year are major.

Small trip expenses stay in Everyday unless the user sets the switch. If this is a problem, a trip label that groups expenses is the next step.
