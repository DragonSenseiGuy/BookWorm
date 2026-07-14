import OSLog
import Supabase
import SwiftUI

@main
struct BookWormApp: App {
    @State private var library = LibraryStore()
    @State private var marketplace = MarketplaceStore()
    private let supabaseClient: SupabaseClient?

    init() {
        do {
            supabaseClient = try SupabaseConfiguration().makeClient()
        } catch {
            supabaseClient = nil
            Logger(subsystem: "bookworm.BookWorm", category: "Configuration")
                .notice("Supabase is not configured: \(error.localizedDescription, privacy: .public)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(library)
                .environment(marketplace)
        }
    }
}
