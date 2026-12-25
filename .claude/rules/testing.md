---
description: Unit and UI test rules
globs: ["**/*Tests/**/*.swift", "**/*Tests.swift"]
paths: ["**/*Tests/**/*.swift", "**/*Tests.swift"]
alwaysApply: false
---

# Testing

- **Use Swift Testing** (`@Test`, `#expect`, `#require`) for unit tests. Use XCTest only for UI tests.
- **Test all money calculations**, including zero, rounding, the thousands rule, and currencies with no decimal digits.
- **Write a test that fails before you correct a bug.**
- **Name a test for the behavior it checks**, such as `typedTenBecomesTenThousandDong`.
- **Never use the network or the real CloudKit container in a unit test.** Use an in-memory repository. Keep merge rules and record conversion in types that a test can call without CloudKit access.
- **Pass in the date, calendar and locale.** Do not read the current ones in tested code.
- **Never use `sleep` to wait.** Use `await` or `waitForExistence`.
- **Never disable a test to make the suite pass.**
