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
- **Never send expense data to a third party** without approval from the user.
- **Use HTTPS only.** Do not add App Transport Security exceptions.
- **Ask for a system permission only when the feature needs it**, and give a clear reason in the usage description.
- **Update the privacy manifest** (`PrivacyInfo.xcprivacy`) when you add an API that Apple requires a reason for.
