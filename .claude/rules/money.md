---
description: Money, currency and expense date rules
globs: ["**/*.swift"]
paths: ["**/*.swift"]
alwaysApply: false
---

# Money

- **Never store or calculate money as `Double` or `Float`.** Use `Decimal`.
- **Never make a `Decimal` from a floating-point literal.** Use an integer or a string: `Decimal(string: "12.34")`.
- **Store the ISO 4217 currency code with each amount.** Never add amounts that have different currencies.
- **Format money with `.formatted(.currency(code:))`.** Never build the string by hand. Some currencies, such as VND, have no decimal digits.
- **Read typed amounts with the user's locale.** The decimal separator can be a comma.
- **Round only for display or at a defined split**, and state the rounding mode. The parts of a split must add up to the original amount.
- **Use `Calendar` for date calculations**, such as the start of a month. Never add seconds.
