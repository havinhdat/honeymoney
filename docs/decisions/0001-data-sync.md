# 0001: Data storage and sync

Status: Accepted, 2026-12-25. This replaces the first decision of the same day, which was Cloud Firestore. The owner decided to join the paid Apple Developer Program, and that removes the main reason against CloudKit. No Firestore code was written.

## Problem

Two people with different Apple Accounts on two iPhones must see and edit the same expenses. The app must work offline.

## Options

| Option | For | Against |
|--------|-----|---------|
| **CloudKit sharing** | Apple service, no extra package. The data stays in the owner's iCloud. No sign-in screen. Invitation by link. | Needs the paid Apple program, also after the first year. We write the merge rules. |
| Cloud Firestore | Free. [Offline storage is on by default](https://firebase.google.com/docs/firestore/manage-data/enable-offline). Merges single fields by itself. | Google holds the data. Each person must sign in. Adds the Firebase and Google Sign-In packages. |
| Google Drive files | Data stays in your own Drive. | We write all the sync code, and there is no documented protection against an overwrite. |
| SwiftData with CloudKit | Least code for one person. | The iOS 27.3 SDK has no shared database option in SwiftData, so it cannot sync two people. |

## Decision

Use CloudKit with [`CKSyncEngine`](https://developer.apple.com/documentation/cloudkit/cksyncengine-5sie5), Apple's class that sends and receives changes.

- `LocalLedgerRepository` stays the local store. The app reads and writes the local file first, and the sync engine copies the changes. Thus the app works offline and without an iCloud account.
- Container: `iCloud.com.havinhdat.honeymoney`. A container is the app's own area in iCloud.
- Access stays behind repository protocols, so that a later change of service does not change the screens.
- No third party gets the expense data.

## How two people share

1. The owner's phone keeps all records in one custom record zone, `Household`, in the owner's private database.
2. The owner opens **Settings > People** and invites the partner. The app shows the system sharing sheet, and the owner sends the link, for example in Messages.
3. The share covers the full zone. `publicPermission` is `none`, so only the invited Apple Account can join. The partner can read and write.
4. The partner taps the link and accepts. The zone then appears in the shared database of the partner.
5. Each phone runs one sync engine for its database: private for the owner, shared for the partner.

An accepted invitation replaces the data on the partner's phone. The app keeps a previous copy and tells the partner first.

### Names

Each expense stores a person id. The name of each person is shared, so both phones show the same real names. Do not store "Me" or "Partner" as a name, because it is wrong on the other phone.

- Both real names are necessary before the owner can send an invitation.
- The phone that accepts the invitation belongs to the partner. The app sets this by itself. If not, the new expenses of the partner get the wrong name. **Settings > People** can change it.

## Records

| Record type | Record name |
|-------------|-------------|
| `Expense` | `Expense:` and a UUID, or the fixed cost id and month |
| `Category`, `FixedCost`, `Person` | The type, `:` and the id of the item |
| `HouseholdSettings` | `HouseholdSettings:settings` |

An expense has: `amountVND`, `day`, `categoryId`, `memo`, `paidBy`, `enteredBy`, `isMajor`, `isMajorChosenByUser`, `original` (amount, currency, rate, rate day), `fixedCostId`, `createdAt`, `updatedAt`, `updatedBy`, `deletedAt`.

`day` is text such as `2026-12-25`, not a timestamp. A timestamp can move to a different day when the phone changes time zone on a trip.

Store `amountVND`, `original` and `memo` of an expense, `prices` and `memo` of a fixed cost, and the name of a category or person in `encryptedValues`. CloudKit then encrypts them on the phone. Decide this before the first production schema, because a field that exists cannot become encrypted later. If CloudKit reports `CKErrorUserDidResetEncryptedDataKey`, send all local data again.

## Conflicts

The app saves with the default policy, which refuses a write when the server record changed. The app then merges three versions: the last version that both had, the local one and the server one.

| Case | Result |
|------|--------|
| Both add expenses | No conflict. Each has its own id. |
| Both edit different fields of one expense | Both edits stay. |
| Both edit the same field | The edit with the later `updatedAt` stays. An old offline edit does not replace a newer one. |
| One edits, one deletes | A delete sets `deletedAt`. The expense stays in Recently Deleted, and either person can restore it. |
| Both phones create the same fixed cost expense | They have the same record name. The server record stays, unless the user edited the local one. |
| Both enter the same purchase | Not a sync conflict, but more probable. The app shows a hint when the other person has an expense with the same day and amount. |

Treat `amountVND` and `original` as one field in a merge. If not, the result can join an amount from one person with a rate from the other.

## Limits

- One request has a maximum of 250 records. The history of about 8,000 expenses needs about 32 requests. Use the batch initializer of `CKSyncEngine.RecordZoneChangeBatch`, which obeys the limit.
- The data of both people uses the iCloud storage of the owner. It is only text, so it is small. If that storage is full, sync stops, and the app must say so.
- The system selects the time of a sync. It is usually fast, but it can be late with low battery or no network. The app also syncs when it opens and on pull to refresh.
- There are two environments. Xcode builds use development, and TestFlight builds use production. [Deploy the schema](https://developer.apple.com/documentation/cloudkit/deploying-an-icloud-container-s-schema) to production before the first TestFlight build.
- After the schema is in production, a field or record type cannot be deleted. Only additions are possible.
- CloudKit is not a backup. A delete syncs to both phones. Keep the JSON export.

## Implementation

| Part | Work |
|------|------|
| `Domain/Sync` | Merge rules. No CloudKit. |
| `LocalLedgerRepository` | Writes the ledger, and keeps the list of changes to send in `sync.json`. For each change it keeps the last version that both phones had. |
| `Data/Sync/SyncCoding` | Changes an item to fields and back |
| `Data/Sync/CloudKit` | `CKSyncEngine`, the invitation and iCloud errors |
| `Data/Sync/Simulated` | A shared folder that behaves like the server. Debug builds only. |

- `CloudSettings.isEnabled` is `false` until the membership is active. Then the app has no Sharing screen and does not use CloudKit.
- The app writes the list of changes before the ledger, so a crash between them sends a change again but does not lose one.
- The app does not keep the CloudKit version of each record. An edit of an old record is refused one time, merged and sent again.
- Names, settings and categories go first, so that a new phone shows real names early.
- A restored backup marks later expenses as deleted. It does not remove records.
- A record that this version cannot read stops the read position. The app asks for an update, and reads the record again after it.

The [two-phone test](../two-phone-test.md) checks this with the simulated server.

## Change the partner

Not supported, 2026-12-26. The owner decided to document this limit and not to build a solution now.

The app has two fixed people, `person-1` and `person-2`. Each expense stores the id, not the name. After sharing stops, the owner keeps all records and can invite another person, but that person also becomes the one who is not the owner:

- A new name for that id also changes the name on all expenses of the first partner.
- The new partner sees the full history.
- **Stop sharing** on the owner's phone ends the share, so the partner loses access to the shared data. Both keep their local copy. It needs a network, so that the app never says that sharing stopped while the partner still has access.

A solution must keep the first partner as a past person and add a new person with a new id. This changes the join step, the payer choice and the People report. Until then, do not give the id of one person to a different person.

## Change the phone

The person ids do not change, so old expenses keep the correct names. Transfer from the old iPhone, or install the app and accept the shared data that it finds. See [0007](0007-start-and-recovery.md).

Do not tap **Stop sharing** on an old phone. It ends sharing for the Apple Account, not only for that phone. Delete the app from the old phone instead.

## If the membership stops

Sync stops working, and no new build is possible. The local file keeps all data on each phone. Export the backup before the last build expires.

## Check first

The simulated server passed these on 2026-12-26. CloudKit itself was started only in a simulator with no iCloud account.

Prove these on two iPhones before daily use:

1. The partner can accept the invitation and see the data.
2. An offline add, edit and delete arrive on the other phone.
3. An edit of the same expense on both offline phones gives the result in the table above.
4. The first upload of the full history completes.
