---
description: Protect secrets and personal financial data
globs: ["**/*.swift", "**/*.plist", "**/*.entitlements", "**/*.xcconfig", "**/*.xcprivacy"]
paths: ["**/*.swift", "**/*.plist", "**/*.entitlements", "**/*.xcconfig", "**/*.xcprivacy"]
alwaysApply: false
---

# Privacy and Security

- **Never commit secrets**, API keys, certificates or provisioning profiles.
- **Never commit real expense data.** Use invented data in tests, previews and screenshots.
- **Store tokens in the Keychain**, never in `UserDefaults` or a file.
- **Send expense data only to the CloudKit private database of the owner,** as `docs/decisions/0001-data-sync.md` specifies, and to the iCloud Drive folder of each user, as `0006-automatic-backup.md` specifies. Ask before you add any other receiver.
- **Never write to the public CloudKit database.** All users of the app can read it.
- **Keep `publicPermission` of the share at `none`**, so that only the invited person can join.
- **Send only a currency and a date to the exchange rate service.** Never send an amount.
- **Never commit a MoneyNote export.**
- **Use HTTPS only.** Do not add App Transport Security exceptions.
- **Ask for a system permission only when the feature needs it**, and give a clear reason in the usage description.
- **Update the privacy manifest** (`PrivacyInfo.xcprivacy`) when you add an API that Apple requires a reason for.
