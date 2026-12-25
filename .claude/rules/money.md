---
description: Money, currency and expense date rules
globs: ["**/*.swift"]
paths: ["**/*.swift"]
alwaysApply: false
---

# Money

- **Read `docs/decisions/0003-money-and-exchange-rates.md`** before you change money code.
- **Never store or calculate money as `Double` or `Float`.** Use `Int` for whole VND. Use `Decimal` for foreign amounts and rates. A `Double` is permitted only for a percentage or a chart position.
- **Never make a `Decimal` from a floating-point literal.** Use an integer or a string: `Decimal(string: "12.34")`.
- **Store each expense in VND.** For a foreign expense, also store the original amount, ISO 4217 currency code, rate and rate day. Never add original amounts together.
- **Apply the thousands rule only to typed VND**, in one domain function: `10` is 10,000 and `82.5` is 82,500.
- **Never recalculate a saved expense with a newer rate.**
- **Format money with `.formatted(.currency(code:))`.** Never build the string by hand. Some currencies, such as VND, have no decimal digits.
- **Read typed amounts with the user's locale.** The decimal separator can be a comma.
- **Round a conversion once**, half up, to whole VND.
- **Store an expense day as `yyyy-MM-dd` text**, not a timestamp, so that a time zone change does not move it.
- **Use `Calendar` for date calculations**, such as the start of a month. Never add seconds.
