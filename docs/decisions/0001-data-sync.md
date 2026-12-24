# 0001: Data storage and sync

Status: Open

## Problem

Two people with different Apple Accounts must see and edit the same expenses.

SwiftData is Apple's newest storage framework. Its automatic iCloud sync covers the devices of one person. Its [CloudKit options](https://developer.apple.com/documentation/swiftdata/modelconfiguration/cloudkitdatabase-swift.struct) are automatic, private and none, with no option for a shared database.

## Options

| Option | For | Against |
|--------|-----|---------|
| Core Data with CloudKit sharing | Apple has a [sample for this case](https://developer.apple.com/documentation/coredata/sharing-core-data-objects-between-icloud-users). No server to operate. Works offline. | Older API, more code to learn. Apple devices only. |
| SwiftData, local only | Easiest to learn. | Each person sees only their own data. A later change to sharing needs a migration. |
| SwiftData with custom CloudKit sharing code | Newer storage API. | You write and maintain the sync code. |
| Hosted backend, such as Firebase or Supabase | Can support Android or web later. | A third party holds the financial data. Needs accounts and access rules. |

## Recommendation

Use Core Data with CloudKit sharing, behind a repository protocol. Build the first screens with an in-memory repository, so that this decision does not block them.

## Decision

None yet.
