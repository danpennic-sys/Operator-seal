import Foundation
import SwiftUI

enum AppTab: Hashable {
    case seal, verify, history
}

struct ContentView: View {
    @State private var selectedTab: AppTab = .seal

    var body: some View {
        TabView(selection: $selectedTab) {
            SealView()
                .tabItem { Label("Seal", systemImage: "key") }
                .tag(AppTab.seal)
            VerifyView()
                .tabItem { Label("Verify", systemImage: "eye") }
                .tag(AppTab.verify)
            HistoryView()
                .tabItem { Label("History", systemImage: "clock") }
                .tag(AppTab.history)
        }
        .tint(.primary)
        .onAppear {
            // Generate a key on first launch if none exists.
            // generateKey() does nothing when a key is already present.
            try? KeychainManager.shared.generateKey()
        }
    }
}
