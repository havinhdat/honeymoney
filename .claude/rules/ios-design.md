---
description: System components, gestures and fast expense entry
globs: ["**/Features/**/*.swift", "**/App/**/*.swift"]
paths: ["**/Features/**/*.swift", "**/App/**/*.swift"]
alwaysApply: false
---

# iOS Design

System components [get a new iOS design by themselves](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass). Custom ones do not.

## Components

- **Use the system component first:** `TabView`, `NavigationStack`, `List`, `Form`, `.sheet`, `.toolbar`, `Menu`, `.searchable`, and Swift Charts for charts.
- **Never put a custom background, blur or shadow** on a navigation bar, tab bar, toolbar or sheet.
- **Never copy the glass look by hand.** Use `.buttonStyle(.glass)` or `.glassEffect()`, and only on controls that float above content.
- **Use SF Symbols** for icons and system colors for chart and category colors.

## Text

- **Never add text that explains a control or states the obvious**, such as "Tap a color" or "December is not complete yet". Make the control clear instead.
- **Keep text that prevents data loss or a wrong amount.**

## Gestures

- **Use the system gesture:** `.swipeActions`, `.contextMenu`, `.refreshable`, sheet drag, and chart selection.
- **Never block the swipe from the left edge** that goes back.
- **Give each gesture a visible button** that does the same thing.
- **Offer Undo after a save or delete.** Do not ask for confirmation first, unless the action cannot be undone.
- **Give haptic feedback with `.sensoryFeedback`** when an expense is saved.

## Expense entry

- **Never add a tap to the main flow:** type the amount, tap a category, saved.
- **Never add a required field.** Give it a default.
- **Never move or resize a category button while the user types.** A tap saves at once, so a moved button saves to the wrong category.
- **Use the system number pad**, open when the screen appears.
