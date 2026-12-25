# 0002: App install and updates

Status: Accepted, 2026-12-25. Changed on the same day: the owner joins the paid program now, because CloudKit needs it.

## Problem

Both iPhones must get updates without a cable. The app will not be in the App Store.

## Options

| Option | Build life | Updates | Cost |
|--------|-----------|---------|------|
| Free Apple account, install from Xcode | [7 days](https://developer.apple.com/support/compare-memberships/) | From the Mac. After one cable pairing, Wi-Fi works. | Free |
| TestFlight, internal testers | [90 days](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview) | Over the air. TestFlight has an automatic update setting. | Paid program, about 99 USD a year |
| Ad hoc build from a web link | [About 12 months](https://support.apple.com/guide/deployment/depce7cefc4d/web) | Tap a link for each update. Each phone must be registered. | Paid program and a file host |
| Firebase App Distribution | As ad hoc | As ad hoc, with Google as the host | Paid program |

The limit comes from Apple app signing. A Google service does not remove it.

## Decision

1. **Now:** join the Apple Developer Program. Until Apple approves it, use the simulator and a free Apple account.
2. **When sync works on both phones:** use TestFlight with an internal group. Add the second person as a user in App Store Connect, turn on automatic distribution for the group, and turn on automatic updates in the TestFlight app.
3. **Fallback:** an ad hoc build.

Do not move daily tracking from MoneyNote to this app before step 2. A free build stops after 7 days.

## Risks

- Upload a new build at least every 90 days, also when nothing changed. Settings shows the last day of a build that Xcode installs. A TestFlight build does not have this data, so add its build date in step 2.
- In 2026, developers [reported TestFlight builds that stopped early](https://developer.apple.com/forums/thread/813703). Apple staff said that it was under investigation. Read the thread again before step 2.
- The data is on the phone and in iCloud, so an expired build does not delete it. A new build shows it again. Do not delete the app before entries sync.
