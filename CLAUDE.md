# Honey Money

An iOS app for two people, a married couple, to track their personal expenses.

The owner is new to iOS development. Explain Apple terms when you first use them, and give exact Xcode steps.

## Status

The app works on one iPhone, with data in a local file. Sync with CloudKit and the automatic backup are built, but they are off (`CloudSettings.isEnabled`) until the owner has the Apple Developer membership. They are tested with a simulated iCloud. The state of each milestone is in `docs/requirements.md`. To run the app, follow `docs/setup.md`.

## Decisions

- UI: SwiftUI
- Language: Swift 6 language mode
- Tests: Swift Testing, and XCTest for UI tests
- Packages: Swift Package Manager, Apple frameworks first
- Oldest iOS version: 27
- Storage and sync: local file, and CloudKit sharing for two people, `docs/decisions/0001-data-sync.md`
- Install and updates: paid Apple Developer Program, then TestFlight, `docs/decisions/0002-app-updates.md`
- Money and exchange rates: `docs/decisions/0003-money-and-exchange-rates.md`
- Major expenses: `docs/decisions/0004-major-expenses.md`
- Fixed costs: `docs/decisions/0005-fixed-costs.md`
- Automatic backup to iCloud Drive: `docs/decisions/0006-automatic-backup.md`
- Start, recovery and reset: `docs/decisions/0007-start-and-recovery.md`

When the owner decides something new, add or update a file in `docs/decisions/` and this list.

## Layout

Xcode adds new files in these folders to the project by itself. Do not edit the project file to add a file.

```
HoneyMoney/
├── HoneyMoney.xcodeproj
├── HoneyMoney-Info.plist   only keys that Xcode cannot generate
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

Run them from the repo root. Use `iPhone 17` for `<device>`. If the simulator name is not found, list the names with `xcrun simctl list devices available`.

```sh
xcodebuild -project HoneyMoney/HoneyMoney.xcodeproj -scheme HoneyMoney -destination 'platform=iOS Simulator,name=<device>' build
xcodebuild -project HoneyMoney/HoneyMoney.xcodeproj -scheme HoneyMoney -destination 'platform=iOS Simulator,name=<device>' test
xcodebuild -project HoneyMoney/HoneyMoney.xcodeproj -scheme HoneyMoney -destination 'platform=iOS Simulator,name=<device>' -only-testing:HoneyMoneyTests test
scripts/test-two-phones.sh
```

Run `scripts/test-two-phones.sh` after a change to sync. See `docs/two-phone-test.md`.

## Rules

Rules are in `.claude/rules/`. Claude Code loads each one when it works on a file that matches `paths`. Write new rules as `.claude/rules/rule-for-rule.md` specifies.

- Logging in code is banned. See `.claude/rules/no-logging.md`.
- Do not add code comments.
- Build and run the tests before you say that a change is complete.
- Write commits as `type: description`, for example `feat: add expense form`.
- Use simple technical English for code, docs and commits.
