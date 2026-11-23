import SwiftUI

struct AppRootView: View {
    var body: some View {
        #if DEBUG
        if let configuration = UITestConfiguration.current {
            UITestMenuHost(configuration: configuration)
        } else {
            ContentView()
        }
        #else
        ContentView()
        #endif
    }
}
