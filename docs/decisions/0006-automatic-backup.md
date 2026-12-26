# 0006: Automatic backup

Status: Accepted and built, 2026-12-26. Off until the owner has the Apple Developer membership, together with sync.

## Problem

Sync is not a backup. A delete or a mistake goes to both phones. The full backup in **Settings > Import and export** works, but only when the user remembers it.

## Options

| Option | For | Against |
|--------|-----|---------|
| iCloud Backup of the iPhone | Already includes the data of the app when it is on. No code. | The user must restore the full iPhone to get the data back. |
| A folder that the user selects in iCloud Drive | Should not need the paid membership | Each user selects a folder. The app can lose access to it, and then backups stop. |
| **The app's own iCloud Drive folder** | Nothing to select. The app always has access. The files are visible in the Files app. | Needs the paid membership and one more iCloud setting |
| A backup in CloudKit | No file to manage | Same service as sync, so one problem can affect both |

The first plan was a folder that the user selects. The owner changed it on 2026-12-26, after they enrolled in the paid program.

## Decision

- The app writes to its own folder in iCloud Drive, **Honey Money**. The backup is on from the start. A switch in **Settings > Import and export** turns it off.
- It writes one full backup each day, the first time that it opens and the data has changed since the last backup. **Back up now** replaces the backup of today.
- It makes no backup when it has no expenses, when it cannot read its data, or before a new phone has received all shared data. A new or damaged phone must not replace good backups.
- An automatic backup never replaces a file. Each phone has its own files, because one Apple Account can have two phones.
- The file has the format of the full backup, so **Restore a backup** reads it. The file picker starts in this folder.
- Keep the last 7 backups, and the last backup of each of the last 12 months. Delete older ones. The data is about 1.7 MB in December 2026, so this is about 35 MB.
- Delete only files with the exact name `Automatic backup yyyy-MM-dd XXXX.json`, where `XXXX` is the code of this phone.
- Show the date of the last backup. Show a warning, with a mark on the Settings tab, when iCloud Drive is off, iCloud storage is full, or the file cannot be written.
- Each phone has its own backups, in the iCloud Drive of its user.
- The file has no password. A person who can open the iCloud Drive of the user can read it. With a password, a forgotten password makes each backup useless.

## Restore

A restore replaces all data. When sharing is on, it changes both phones, and expenses that are not in the backup go to **Recently deleted**. The app says this before it starts.

A new install offers the latest backup when there is no shared data, see [0007](0007-start-and-recovery.md).

## Parts

| Part | Work |
|------|------|
| `Domain/BackupRetention` | Which backups to delete |
| `Data/Backup/BackupFolder` | Finds the folder, writes, deletes, and reads the upload state |
| `App/AutomaticBackup` | State for the screen, the switch, and a hash of the last data to find a change |

`CloudSettings.isEnabled` turns on sync and this backup together. The simulated iCloud writes backups in the data folder of the app.

## Check first

Tests cover the rules with a local folder. iCloud Drive itself is not tested. Prove these on an iPhone:

1. The **Honey Money** folder and the first backup appear in the Files app, and on iCloud.com.
2. A backup made with no network shows "Waiting for iCloud", and uploads later.
3. With iCloud Drive off for the app, Settings shows the warning.
4. **Restore a backup** opens in the folder, and a restore gives the same data. Do this also with a file that iOS removed from the iPhone to save space.
