import SwiftUI

@main
struct HoneyMoneyApp: App {
    @State private var store = AppDependencies.makeStore(arguments: ProcessInfo.processInfo.arguments)

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
        }
    }
}
