---
description: How to throw, handle and show errors
globs: ["**/*.swift"]
paths: ["**/*.swift"]
alwaysApply: false
---

# Error Handling

- **Never write an empty `catch`.** Handle the error or throw it again.
- **Never use `try?` on a save, delete or sync operation.** The user can lose data and not know.
- **Define a typed `enum` that conforms to `Error`** for failures that the app can handle.
- **Show the user what failed and what to do next.** Do not show raw system error text.
- **Keep the user's input after a failed save** so that they can try again.
- **Never use `fatalError` for a condition that can occur at run time**, such as no network or bad input.
