---
description: Swift 6 concurrency rules
globs: ["**/*.swift"]
paths: ["**/*.swift"]
alwaysApply: false
---

# Concurrency

- **Use the Swift 6 language mode**, with Default Actor Isolation set to `MainActor` and Approachable Concurrency on.
- **Use `async`/`await`.** Do not add new code with `DispatchQueue`, completion handlers or Combine.
- **Keep code on the main actor by default.** Move work off it with `@concurrent` or an `actor` only when the work is slow enough to block the UI.
- **Never silence the compiler** with `@unchecked Sendable`, `nonisolated(unsafe)` or `@preconcurrency`. Correct the design.
- **Start async work in a view with `.task`**, because SwiftUI cancels it when the view goes away. Do not start it with `Task {}` in `onAppear`.
- **Do not treat `CancellationError` as a failure** to show to the user.
- **Mark types in `Domain` and `Data` as `nonisolated` and `Sendable`**, so that code off the main actor can use them.
