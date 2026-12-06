import OSLog
import Supabase
import SwiftUI

@main
struct BookWormApp: App {
    @State private var library: LibraryStore
    @State private var marketplace: MarketplaceStore
    @State private var authentication: AuthenticationStore

    init() {
        #if DEBUG
        if UICapture.isActive {
            let stores = UICapture.makeStores()
            _library = State(initialValue: stores.library)
            _marketplace = State(initialValue: stores.marketplace)
            _authentication = State(initialValue: stores.authentication)
            return
        }
        #endif
        _library = State(initialValue: LibraryStore())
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
            rootView
                .environment(library)
                .environment(marketplace)
                .environment(authentication)
                .preferredColorScheme(.dark)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .task { authentication.start() }
                .onOpenURL { url in
                    Task { await authentication.handleOpenURL(url) }
                }
        }
    }

    @ViewBuilder
    private var rootView: some View {
        #if DEBUG
        if let screen = UICapture.screen {
            UICaptureRoot(screen: screen)
        } else {
            ContentView()
        }
        #else
        ContentView()
        #endif
    }
}
