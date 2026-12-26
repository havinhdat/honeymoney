import SwiftUI

@main
struct HoneyMoneyApp: App {
    @UIApplicationDelegateAdaptor private var appDelegate: AppDelegate
    @State private var store = AppDependencies.makeStore(arguments: ProcessInfo.processInfo.arguments)

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
        }
    }
}
