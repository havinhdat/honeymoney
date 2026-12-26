# 0006: Automatic backup

Status: Planned, 2026-12-26. The owner wants it, but not now. Nothing is built.

## Problem

Sync is not a backup. A delete or a mistake goes to both phones. The full backup in **Settings > Import and export** works, but only when the user remembers it.

## Options

| Option | For | Against |
|--------|-----|---------|
| iCloud Backup of the iPhone | Already includes the data of the app when it is on. No code. | The user must restore the full iPhone to get the data back. |
| **A folder that the user selects in iCloud Drive** | Should not need the paid membership. The files are visible in the Files app. | The user selects the folder one time. The app can lose access to it. |
| The app's own iCloud Drive folder | No folder to select | Needs the paid membership and one more iCloud setting |
| A backup in CloudKit | No file to manage | Same service as sync, so one problem can affect both |

## Decision

- The user selects a folder one time in **Settings > Import and export**. The app stores a bookmark, which is a saved permission to use that folder again.
- The app writes one full backup each day, the first time that it opens and the data has changed since the last backup.
- The file has the format of the full backup that exists now, so **Restore a backup** can read it.
- Keep the last 7 daily backups, and one backup for each of the last 12 months. Delete older ones. The data is about 1.7 MB in December 2026, so this is about 35 MB.
- Delete only files that this feature made, never another file in the folder.
- Show the date of the last backup. If a backup fails, show a warning and what to do.
- Each phone has its own folder and its own backups.
- The file has no password. A person who can open the iCloud Drive of the user can read it. With a password, a forgotten password makes each backup useless.

## Check first

1. The app can still write to the folder after a restart of the iPhone and after an app update.
2. A backup that starts with no network arrives in iCloud Drive later.
3. A deleted or renamed folder gives a warning, not a silent failure.
4. A restore from a daily backup gives the same data.
