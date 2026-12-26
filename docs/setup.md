# Setup

## 1. Install Xcode

Xcode is Apple's tool to write, build and run iOS apps.

1. Install Xcode from the Mac App Store. The download is large.
2. Open Xcode one time and accept the license. Select the iOS platform when it asks what to install.
3. Point the command line tools to Xcode:

   ```sh
   sudo xcode-select -s /Applications/Xcode.app
   xcodebuild -version
   ```

## 2. Run in the simulator

The simulator is an iPhone that runs in a window on your Mac. It needs no Apple account.

1. Open `HoneyMoney/HoneyMoney.xcodeproj` in Xcode.
2. At the top of the window, select an iPhone simulator, such as **iPhone 17**.
3. Press **Cmd+R** to build and run. Press **Cmd+U** to run the tests.

## 3. Run on your iPhone

A free Apple account can run the app on your own iPhone for 7 days at a time. With the paid program in section 4, this limit goes away. See [decision 0002](decisions/0002-app-updates.md).

1. In Xcode, select **Xcode > Settings > Accounts** and add your Apple Account.
2. Select the blue project icon at the top of the file list, then the **HoneyMoney** target, then **Signing & Capabilities**. A target is one product that Xcode builds.
3. In **Team**, select your name with "(Personal Team)". Signing proves to the iPhone who built the app.
4. If Xcode says that the bundle identifier is not available, change it to another unique name.
5. Connect the iPhone with a cable and tap **Trust**. On the iPhone, turn on **Settings > Privacy & Security > Developer Mode** and restart it.
6. Select your iPhone at the top of the window and press **Cmd+R**.
7. The first time, the iPhone does not trust the app. Go to **Settings > General > VPN & Device Management**, select your account and tap **Trust**.

After this, select **Window > Devices and Simulators** and turn on **Connect via network** to install without a cable on the same Wi-Fi.

To import your history, put the MoneyNote CSV in the Files app of the iPhone, for example with AirDrop. In the app, open **Settings > Import and export > Import from MoneyNote**.

## 4. Join the Apple Developer Program

Do this to turn on sync and the automatic backup. It costs about 99 USD a year. Only you can do these steps, because they need your identity and your payment.

1. Use the Apple Account that you want to own the app for many years. It must have [two-factor authentication](https://developer.apple.com/programs/enroll/).
2. Install the **Apple Developer** app from the App Store on your iPhone, or open the [enrollment page](https://developer.apple.com/programs/enroll/).
3. Enroll as an **Individual**. Type your legal name, not a nickname, and pay with your own card. If not, the approval is late.
4. Use the same device for all the enrollment steps.
5. Wait for the email from Apple that says the membership is active.

Your partner does not need a membership. They need only an Apple Account with iCloud on.

## 5. Turn on iCloud in Xcode

Do this after the membership is active.

1. In Xcode, open **HoneyMoney** target **> Signing & Capabilities**. In **Team**, select your name without "(Personal Team)".
2. Select **+ Capability** and add **iCloud**. Select **CloudKit** and **iCloud Documents**. The second one is for the automatic backup. A capability is a permission for an Apple service.
3. Under **Containers**, select **+** and type `iCloud.com.havinhdat.honeymoney`. If you changed the bundle identifier in section 3, tell the agent before you do this step. A container cannot be deleted later.
4. Add the **Background Modes** capability and select **Remote notifications**. This lets iCloud tell the app about a change.
5. On both iPhones, make sure that **Settings > your name > iCloud** is on, and that **iCloud Drive** is on.

Then ask an agent to do these steps:

1. Set `isEnabled` in `CloudSettings.swift` to `true`.
2. Run the checks in "Check first" of decisions [0001](decisions/0001-data-sync.md), [0006](decisions/0006-automatic-backup.md) and [0007](decisions/0007-start-and-recovery.md) on both iPhones.
3. Deploy the CloudKit schema to production before the first TestFlight build.

To see sync before you have the membership, follow [two-phone-test.md](two-phone-test.md).
