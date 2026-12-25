---
description: Swift naming, types, comments and dependencies
globs: ["**/*.swift"]
paths: ["**/*.swift"]
alwaysApply: false
---

# Swift Style

- **Follow the [Swift API Design Guidelines](https://www.swift.org/documentation/api-design-guidelines/).** Types use `UpperCamelCase`. All other names use `lowerCamelCase`.
- **Never add code comments.** Use clear names and small functions instead.
- **Prefer `struct` and `enum`.** Use `class` only when you need shared identity, such as an `@Observable` model.
- **Prefer `let` to `var`.**
- **Never use `!` to force unwrap, `try!` or `as!`.** Use `guard let`, `if let` or `try`.
- **Use an `enum` for a fixed set of values**, not a `String`.
- **Keep one main type per file.** The file name is the type name.
- **Use Apple frameworks first.** Ask the user before you add a third-party package. Add packages with Swift Package Manager only. No package is approved now.
