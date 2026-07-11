import SwiftUI

@main
struct BookWormApp: App {
    @State private var library = LibraryStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(library)
        }
    }
}
