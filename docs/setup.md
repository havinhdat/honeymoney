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

## 2. Create the project

1. In Xcode, select **File > New > Project > iOS > App**.
2. Set these values:
   - Product Name: `HoneyMoney`
   - Interface: SwiftUI
   - Language: Swift
   - Testing System: Swift Testing with XCTest UI Tests
   - Storage: None, until [decision 0001](decisions/0001-data-sync.md) is closed
3. Save it in the root of this repo. Clear **Create Git repository**, because the repo exists.
4. In **Build Settings**, set Swift Language Version to 6. Make sure that Default Actor Isolation is `MainActor` and Approachable Concurrency is on.
5. Select an iPhone simulator and press **Cmd+R**. The template app must start.

## 3. Apple account

The simulator needs no Apple account. A free account can run the app on your own iPhone for a short time. The paid Apple Developer Program is necessary for CloudKit, TestFlight and the App Store.
