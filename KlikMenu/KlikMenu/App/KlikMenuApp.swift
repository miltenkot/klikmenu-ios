import SwiftUI

@main
struct KlikMenuApp: App {
    init() {
        AppBootstrap.configure()
    }

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .modifier(MemoryWarningModifier())
        }
    }
}
