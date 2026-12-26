# Two-phone sync test

This test runs the app on two simulators at the same time. They share one simulated iCloud, which is a folder on the Mac. It needs no Apple account and no membership.

## Run it

```sh
scripts/test-two-phones.sh
```

The script builds the app, makes the simulators **Honey Sync Owner** and **Honey Sync Partner** if they do not exist, and runs one test on each. It removes the app and its data from these two simulators only. It takes a few minutes.

If it fails, it prints the errors and the folder with the logs. To use another iPhone model, delete the two simulators and set `DEVICE_TYPE`, for example `DEVICE_TYPE="iPhone 17e"`.

A normal test run skips this test, because it needs both simulators.

## What it checks

1. The owner adds names and an expense, and sends an invitation. The partner joins and sees the expense.
2. Both phones go offline and edit the same expense. The owner changes the amount and the memo, then the partner changes the amount.
3. The partner adds an expense offline, under the correct name.
4. Both phones go online. Both show the later amount, the memo of the owner and the new expense.
5. The owner deletes an expense, and it goes away on the partner's phone.

The test is `HoneyMoneyUITests/TwoPhoneSyncTests.swift`. The phones wait for each other with small files in the shared folder.

## Try it by hand

Install a Debug build on two simulators, then start each one with the same folder:

```sh
xcrun simctl launch <device id> com.havinhdat.honeymoney -simulated-cloud /tmp/honeymoney-cloud
```

Use **Settings > Sharing**. The **Simulated iCloud** section has a switch for no network and a button to open the invitation. This mode keeps its data apart from the real data of the app. To start again, delete the folder and the app.

## What it does not check

The simulated iCloud does not use CloudKit. The connection to Apple, the invitation link and background updates need the membership and two iPhones. See "Check first" in [0001](decisions/0001-data-sync.md).
