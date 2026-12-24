---
description: SwiftUI view structure, state, accessibility and text
globs: ["**/*.swift"]
paths: ["**/*.swift"]
alwaysApply: false
---

# SwiftUI

- **Use SwiftUI for all screens.** Use UIKit only when SwiftUI has no equivalent.
- **Use `@Observable`**, not `ObservableObject` and `@Published`.
- **Pick state by owner:** `@State` for state the view owns, `@Binding` or `@Bindable` for state it edits, `@Environment` for shared dependencies, plain `let` for the rest. Mark `@State` as `private`.
- **Keep business logic out of `body`.** Put it in a model or a domain type that a test can call.
- **Split a view when `body` is longer than about 50 lines.**
- **Use `NavigationStack`**, not `NavigationView`.
- **Add a `#Preview` for each screen** with sample data. Never use real expenses.
- **Use system text styles** such as `.font(.body)`, so that Dynamic Type works. Do not set fixed font sizes.
- **Use semantic colors**, so that dark mode works. Never show meaning with color alone.
- **Give each icon-only button an accessibility label.**
- **Put user-facing text in a String Catalog.**
