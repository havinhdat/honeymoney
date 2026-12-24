---
description: Logging in code is banned
globs: ["**/*.swift"]
paths: ["**/*.swift"]
alwaysApply: false
---

# No Logging

- **Never add log statements** to app or test code. This includes `print`, `debugPrint`, `dump`, `NSLog`, `os_log`, `Logger` and `OSLog`.
- **Never add a logging, analytics or crash-report package.**
- **Never replace a log with a wrapper**, a file write, or a `#if DEBUG` block that prints.
- **Do not swallow an error because you cannot log it.** Throw it, or show the user a clear message. See `error-handling.md`.
- **To debug, use Xcode breakpoints** and the variables view. Do not commit debug code.
- **To prove behavior, write a test.**
