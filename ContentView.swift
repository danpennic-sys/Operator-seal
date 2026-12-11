import SwiftUI

enum AppTab {
  case seal, verify, history
}

struct ContentView: View {
  @State private var selectedTab: AppTab = .seal
  @StateObject private var keychain = KeychainManager()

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
    .accentColor(.primary)
    .onAppear {
      // Generate a key on first launch if none exists.
      do { _ = try keychain.loadPrivateKey() }
      catch { try? keychain.generateKey() }
    }
  }
}
