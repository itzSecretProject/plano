import SwiftUI

@main
struct PlanoApp: App {
    @StateObject private var workspace = Workspace()

    init() {
        SecurityGuard.shared.runChecks()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(workspace)
                .preferredColorScheme(.dark)
        }
    }
}
