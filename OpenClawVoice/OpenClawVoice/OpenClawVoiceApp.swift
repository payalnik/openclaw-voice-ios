import SwiftUI

@main
struct OpenClawVoiceApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .onAppear {
                    // Prevent device from sleeping
                    UIApplication.shared.isIdleTimerDisabled = true
                }
        }
    }
}
