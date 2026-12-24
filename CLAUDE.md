# Honey Money

An iOS app for two people, a married couple, to track their personal expenses.

The owner is new to iOS development. Explain Apple terms when you first use them, and give exact Xcode steps.

## Status

The repo has rules and docs only. There is no Xcode project yet. To create it, follow `docs/setup.md`.

## Decisions

- UI: SwiftUI
- Language: Swift 6 language mode
- Tests: Swift Testing, and XCTest for UI tests
- Packages: Swift Package Manager, Apple frameworks first
- Storage and sync: open, see `docs/decisions/0001-data-sync.md`

## Target layout

Xcode creates the outer folders. Add an inner folder when its first file exists.

```
HoneyMoney/
├── HoneyMoney.xcodeproj
├── HoneyMoney/
│   ├── App/         entry point and dependency setup
│   ├── Features/    one folder per screen or flow
│   ├── Domain/      expense types and calculations, no UI or storage imports
│   ├── Data/        repositories, storage and sync
│   └── Resources/   assets and String Catalog
├── HoneyMoneyTests/
└── HoneyMoneyUITests/
```

`Features` and `Data` can import `Domain`. `Domain` must not import them.

## Commands

These work after the Xcode project exists. Run them from the repo root. If the simulator name is not found, list the names with `xcrun simctl list devices available`.

```sh
xcodebuild -project HoneyMoney/HoneyMoney.xcodeproj -scheme HoneyMoney -destination 'platform=iOS Simulator,name=<device>' build
xcodebuild -project HoneyMoney/HoneyMoney.xcodeproj -scheme HoneyMoney -destination 'platform=iOS Simulator,name=<device>' test
```

## Rules

Rules are in `.claude/rules/`. Claude Code loads each one when it works on a file that matches `paths`. Write new rules as `.claude/rules/rule-for-rule.md` specifies.

- Logging in code is banned. See `.claude/rules/no-logging.md`.
- Do not add code comments.
- Build and run the tests before you say that a change is complete.
- Write commits as `type: description`, for example `feat: add expense form`.
- Use simple technical English for code, docs and commits.
