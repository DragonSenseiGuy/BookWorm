import OSLog
import Supabase
import SwiftUI

@main
struct BookWormApp: App {
    @State private var library = LibraryStore()
    @State private var marketplace: MarketplaceStore
    @State private var authentication: AuthenticationStore

    init() {
        do {
            let client = try SupabaseConfiguration().makeClient()
            _marketplace = State(initialValue: MarketplaceStore(client: client))
            _authentication = State(initialValue: AuthenticationStore(client: client))
        } catch {
            _marketplace = State(
                initialValue: MarketplaceStore(
                    configurationError: error.localizedDescription
                )
            )
            _authentication = State(
                initialValue: AuthenticationStore(
                    client: nil,
                    configurationError: error.localizedDescription
                )
            )
            Logger(subsystem: "bookworm.BookWorm", category: "Configuration")
                .notice("Supabase is not configured: \(error.localizedDescription, privacy: .public)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(library)
                .environment(marketplace)
                .environment(authentication)
                .preferredColorScheme(.dark)
                .task { authentication.start() }
                .onOpenURL { url in
                    Task { await authentication.handleOpenURL(url) }
                }
        }
    }
}
