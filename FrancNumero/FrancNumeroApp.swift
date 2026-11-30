import SwiftUI

@main
struct FrancNumeroApp: App {
    @StateObject private var store = AppStore()
    @StateObject private var scenes = SceneStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(scenes)
        }
    }
}
