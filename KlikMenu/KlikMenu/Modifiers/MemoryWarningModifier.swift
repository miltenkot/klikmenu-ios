import SwiftUI
#if DEBUG
import UIKit
#endif

struct MemoryWarningModifier: ViewModifier {
    func body(content: Content) -> some View {
        #if DEBUG
        content.task {
            for await _ in NotificationCenter.default.notifications(
                named: UIApplication.didReceiveMemoryWarningNotification
            ) {
                guard !Task.isCancelled else { return }
                print("⚠️ Memory warning received")
            }
        }
        #else
        content
        #endif
    }
}
