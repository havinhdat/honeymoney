# 0007: Start, recovery and reset

Status: Accepted and built, 2026-12-26. Off until the owner has the Apple Developer membership, together with sync and backup.

## Problem

A new install is empty. If it sends its default categories and settings before it reads iCloud, it can replace the changed ones on all phones. It can also hide the good backup of the old phone.

## Decision

A new install looks in iCloud before it sends or backs up anything:

1. **Shared data found:** ask to use it.
2. **No shared data, but a backup found:** ask to restore the latest one.
3. **Nothing found:** start empty, with no question.
4. **iCloud cannot answer**, for example with no network: the user can add expenses. The app makes no automatic backup, refuses **Invite**, and looks again each time that it opens.

**Not now** ends the search. The app does not ask again.

Expenses that the user added before the answer are kept. If shared data has the same category, person or setting, the shared one stays.

## States

| State | Data | Next state |
|-------|------|------------|
| New | Empty or a few new expenses | Alone, Owner or Partner |
| Alone | Only on this iPhone, with a daily backup | Owner by **Invite**, Partner by an invitation |
| Receiving | Shared data arrives. No backup and no new fixed cost expenses until it is complete. | Owner or Partner |
| Owner | Local copy, and shared data in the iCloud of this user | Alone by **Stop sharing** |
| Partner | Local copy, and shared data in the iCloud of the owner | Alone by **Stop sharing**, or when the owner removes them |

Each phone always keeps a full local copy. The return to Alone does not delete it.

## Ways to start

| Case | Result |
|------|--------|
| First install, no data in iCloud | Starts empty |
| New install, the user is the owner | Offers the shared data, and continues as the owner. The partner stays connected. |
| New install, the user is the partner | Offers the shared data, and continues as the partner. No new invitation is necessary. |
| New install, no sharing, backup exists | Offers the latest backup, then asks whose iPhone it is |
| Transfer from the old iPhone | Data and state move. There is no question. |
| Second phone, same Apple Account, sharing on | Both phones use the same shared data |
| Second phone, same Apple Account, sharing off | Two separate copies. The backup can be restored, but later changes do not reach the other phone. |
| Invitation accepted on a phone that has expenses | The shared data replaces them, after a warning |
| Partner stops sharing, then taps **Invite** | The partner becomes the owner of a new, separate household, with a copy of all expenses. The first household does not change. |
| Owner stops sharing | The partner loses access and keeps a local copy. The shared data stays in the iCloud of the owner. |
| Owner then taps **Invite** | The partner needs the new invitation. The owner continues with the same shared data. The later edit of an expense stays. For categories, names and settings, the shared value stays. |

Each phone writes its own backup files, so two phones with one Apple Account do not replace the files of each other. A reinstall gives the phone a new file name. The app does not delete the files of the old name.

## Reset and restart

| Goal | Steps |
|------|-------|
| Make this iPhone the same as the shared data | **Settings > Sharing > Reset to shared data**. It needs a network. Changes that did not reach iCloud are lost. |
| Connect a phone that is alone to its shared data | **Settings > Sharing > Use shared data from iCloud**. Local expenses are kept and sent. |
| Go back to an earlier day | **Settings > Import and export > Restore a backup**. When sharing is on, it changes both phones. |
| Start empty on this iPhone | Delete the app, install it again, and select **Not now**. |
| Start empty everywhere | See below |

There is no button that erases all data. Deleting the app removes only the local copy. The shared data and the backups stay in iCloud, so **Invite** connects to the old shared data again.

To start empty everywhere, export a full backup, delete the app from both phones, then delete the Honey Money data in the iCloud storage settings of the owner. This also deletes the automatic backups of the owner, and it cannot be undone.

## Limits

- iCloud Drive can list files late on a new phone. The app then finds no backup at first. It looks again at the next open while it has no expenses. **Restore a backup** always works by hand.

## Check first

The simulated iCloud passed these cases. Prove these with real iCloud:

1. Delete and install the app on the owner's phone. The app offers the shared data, and changed categories stay.
2. The same on the partner's phone, with no new invitation.
3. The same with no network, then with a network.
4. With sharing off, a new install offers the latest backup.
5. **Reset to shared data** downloads all expenses.
6. **Stop sharing** on the owner's phone ends sharing on the partner's phone.
