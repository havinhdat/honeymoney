# 0003: Money and exchange rates

Status: Accepted, 2026-12-25

## VND

- Store VND as a whole number.
- In the entry field, the typed number is in thousands: `10` is 10,000 VND.
- The decimal key gives smaller values: `82.5` is 82,500 VND and `123.45` is 123,450 VND. In the old data, 11% of manual entries are not a multiple of 1,000, so this key is necessary.
- Show the full amount while the user types.

## Foreign currency

- The typed number is the exact amount, with no thousands rule.
- Store the result in VND for all reports. Also store the original amount, currency, rate and rate day.
- The rate is fixed when the expense is saved. A later rate does not change an old expense.
- Round to a whole VND, half up.
- The user can type a different rate, for example from a card statement. It applies to that expense only. The next one uses the daily rate again.
- The entry screen keeps the last used currency until the user changes it, so that a trip does not need an extra tap for each expense.

## Rate source

Use [Frankfurter](https://frankfurter.dev), daily rates. It is free, needs no key, and has VND and past dates. Test on 2026-12-25: JPY and USD to VND both worked. Another source, `open.er-api.com`, gave a JPY rate within 0.3%.

`GET https://api.frankfurter.dev/v2/rates?base=JPY&quotes=VND&date=2026-12-25`

- Send only the currency and the date. Never send an amount.
- Save the last rate for each currency. When there is no network, use it and show its date.
- If there is no saved rate, ask the user to type one. Do not block the save for another reason.

A card can use a rate that is a few percent different, plus a fee. The app does not try to predict this.
