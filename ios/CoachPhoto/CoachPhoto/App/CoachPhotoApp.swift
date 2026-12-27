import SwiftUI

@main
struct CoachPhotoApp: App {
    @StateObject private var studio = Studio()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            TabView {
                DirectView().tabItem { Label("Direct", systemImage: "camera.viewfinder") }
                JournalView().tabItem { Label("Journal", systemImage: "photo.stack") }
                ReglagesView().tabItem { Label("Réglages", systemImage: "slider.horizontal.3") }
            }
            .tint(.corail)
            .environmentObject(studio)
            .onChange(of: phase) { _, p in if p == .active { studio.reprendre() } }
        }
    }
}

extension Color {
    static let corail = Color(red: 0.92, green: 0.36, blue: 0.24)
    static let petrole = Color(red: 0.05, green: 0.29, blue: 0.31)
}
