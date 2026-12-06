# BookWorm

<img src="BookWorm/Assets.xcassets/AppIcon.appiconset/AppIcon.png" alt="BookWorm logo" width="128">

BookWorm is an iOS app for discovering books, keeping a personal reading list, and buying or selling used books with other readers. The catalog comes from Google Books, saved books and reading progress stay on the device, and the optional marketplace syncs through Supabase.

## Demo

[Check out the demo!](https://cdn.adityan.dev/hackclub/bookworm-demo.mp4)


## What it does

- Searches Google Books by title, author, ISBN, subject, or genre.
- Shows book details, cover art, ratings, previews, and publication information when available.
- Saves books, recently viewed titles, and reading progress locally.
- Lets authenticated readers publish and browse used-book listings.
- Updates marketplace listings in real time between signed-in users.
- Keeps the cart local and clearly reports that online checkout is not implemented; it never claims that a payment or order succeeded.
- Adapts to light and dark mode, Dynamic Type, VoiceOver, iPhone, and iPad.

## How it works

The app uses SwiftUI views backed by observable stores:

- `CatalogStore` and `GoogleBooksService` load and map public Google Books data.
- `LibraryStore` persists saved books, recent activity, and reading progress on the device.
- `AuthenticationStore` restores Supabase sessions and handles email/password authentication.
- `MarketplaceStore` performs listing CRUD, reconciles Realtime changes, and removes unavailable listings from local carts.
- PostgreSQL migrations in `supabase/migrations` define the marketplace tables, constraints, triggers, Realtime publication, and Row Level Security policies.

Missing network data, credentials, cover art, or optional videos produce intentional fallback states rather than crashes. Video cards only appear when their matching MP4 resource is bundled.

## Tech stack

- Swift 5 and SwiftUI
- Xcode 26.5 / iOS 26.5
- [Google Books API](https://developers.google.com/books) for catalog metadata
- [Supabase Swift](https://github.com/supabase/supabase-swift) 2.51.0 for authentication, Postgres, and Realtime
- AVKit for optional bundled vertical videos

## Run in the iOS Simulator

No paid Apple Developer account and no API credentials are required to build or explore the catalog.

1. Clone this repository using the **Code** button on GitHub.
2. Open `BookWorm.xcodeproj` in Xcode 26.5 or newer.
3. Let Xcode resolve the Swift package dependencies.
4. Select the shared **BookWorm** scheme and an iOS 26.5 simulator, such as iPhone 17.
5. Press **Run** (`⌘R`).

The home catalog works without a Google Books key, subject to the API's public quota. Without Supabase credentials, the Sell and Buy tabs show a configuration message while the rest of the app remains usable.

## Optional marketplace setup

To run the shared marketplace with your own Supabase project:

1. Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig`.
2. Add a Google Books API key if desired, plus your Supabase project URL and publishable/anon key. `Local.xcconfig` is ignored by Git.
3. Apply these migrations in order using the Supabase SQL Editor or CLI:
   - `supabase/migrations/20260714000000_create_listings.sql`
   - `supabase/migrations/20260715000000_add_listing_invalidations.sql`
4. In Supabase Authentication → URL Configuration, allow `bookworm://auth/callback` as a redirect URL.
5. Confirm email/password authentication and Realtime are enabled, then rebuild the app.

Never put a Supabase service-role key in this app. The checked-in database policies are designed for a public client using only a publishable/anon key.

## AI disclosure

AI coding assistance was used during implementation, debugging and build verification. Product direction and final acceptance remained with me.