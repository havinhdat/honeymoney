---
description: Local storage, CloudKit sync and conflict rules
globs: ["**/*.swift", "**/*.entitlements"]
paths: ["**/*.swift", "**/*.entitlements"]
alwaysApply: false
---

# Persistence

- **Read `docs/decisions/0001-data-sync.md` before you change storage code.** For fixed costs, also read `0005-fixed-costs.md`.
- **Access storage only through a repository protocol.** Only `Data` can import CloudKit. The exceptions are the sharing sheet in `Features` and the invitation in `App`. Do not add SwiftData or Core Data.
- **Write to the local store first**, then let the sync engine send the change. Never wait for iCloud before you show a save as done.
- **Give each record a `UUID`.** For an expense from a fixed cost, make the id from the fixed cost id and the month.
- **Never write over a newer server record.** Keep the default save policy, and merge when CloudKit reports `serverRecordChanged`.
- **Add each new stored field to `SyncCoding` and `ThreeWayMerge`**, or it does not reach the other phone.
- **Merge field by field**, as the conflict table in `0001` specifies. Treat `amountVND` and `original` as one field.
- **Set `updatedBy` and `updatedAt`** on every write.
- **Never delete an expense, category or fixed cost record.** Set `deletedAt` or `archivedAt`.
- **Save the state of the sync engine** each time that it changes. Without it, the engine reads all data again.
- **Put amounts, memos and names in `encryptedValues`.** A field cannot become encrypted later.
- **Never store a future expense.**
- **Never delete or rename a stored field** after real data exists. Add a new field, and read old records without it. CloudKit also refuses this in production.
- **Show the user a sync or backup problem that they must correct**, such as no iCloud account or full iCloud storage.
- **Use an in-memory repository** for tests and previews.
