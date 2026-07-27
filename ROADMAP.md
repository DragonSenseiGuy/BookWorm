# BookWorm Implementation Roadmap

This document is the source of truth for replacing the BookWorm mockup with a working app. Keep phases small: complete and verify one phase before starting the next.

## Product decisions

- The initial audience is children and young adults.
- The app calls the Google Books API directly for catalog metadata.
- Shared marketplace listings, ownership, and authentication use Supabase.
- Supabase is introduced incrementally; complete and verify one marketplace phase before starting the next.
- Listing prices are stored on the server as integer US cents, never floating-point values.
- The cart remains local until server-backed orders and payments are designed.
- The app must never claim that an order succeeded without confirmation from a trusted payment backend.
- Google Books has no true trending endpoint, so "Trending Books" uses a curated juvenile-fiction relevance query.
- Book catalog data comes from Google Books. Saved books, recent books, and reading progress belong to the app and are stored locally.
- Reel videos are bundled MP4 files. Social accounts, comments, and follows are outside the first release.
- Missing API fields, artwork, network access, or video files must produce intentional fallback UI rather than broken screens.

## Phase 1 — Catalog foundation

**Status: Complete**

- [x] Replace the mock-only `Book` shape with an app-facing catalog model.
- [x] Add Codable response types for Google Books volume responses.
- [x] Map incomplete API responses safely into app books.
- [x] Add a `GoogleBooksService` using `URLSession` and Swift concurrency.
- [x] Support text search, subject search, pagination, relevance/newest ordering, and an optional API key.
- [x] Preserve the existing mockup UI while the new data layer is not connected.
- [x] Verify the app builds.

## Phase 2 — Live home feed, search, and genres

**Status: Complete**

- [x] Add an observable catalog store with loading, results, error, refresh, and request-cancellation state.
- [x] Configure the Google Books API key without committing the key to source control.
- [x] Load the home feed from a curated juvenile-fiction query.
- [x] Make search submission and genre chips issue real API requests.
- [x] Add loading, empty, offline/error, and retry states.
- [x] Keep existing results visible while refreshing.

## Phase 3 — Covers and book details

**Status: Complete**

- [x] Render HTTPS Google Books cover images with the existing artwork as a fallback.
- [x] Open a detail screen when a book is tapped.
- [x] Show title, authors, description, publisher/date, page count, categories, and rating when available.
- [x] Open Google preview and information links with native controls.
- [x] Handle missing metadata without empty labels or malformed layouts.

## Phase 4 — Local library and reading activity

**Status: Complete**

- [x] Save and unsave books locally.
- [x] Record recently viewed books.
- [x] Populate Continue Reading from local activity and hide it when empty.
- [x] Persist reading progress locally.
- [x] Do not add accounts or cloud synchronization in this phase.

## Phase 5 — Bundled video playback

**Status: Complete**

- [x] Add a documented `Videos` resource folder and reel-to-filename metadata.
- [x] Replace animated cover placeholders with `AVPlayer` playback.
- [x] Autoplay and loop only the active reel; pause inactive or dismissed reels.
- [x] Drive the scrubber from real playback time and add mute/unmute.
- [x] Show a useful placeholder when a configured MP4 has not been added yet.
- [x] Make Share use the native share sheet; keep likes/bookmarks local.

## Phase 6 — Final integration and polish

**Status: Complete**

- [x] Remove remaining fake catalog and engagement data that could mislead users.
- [x] Check Dynamic Type, VoiceOver labels, dark mode, iPhone, and iPad layouts.
- [x] Verify offline behavior, slow requests, malformed responses, and missing videos.
- [x] Run a clean release build.
- [x] Complete a smoke test on a physical device and address the reported issues.

## Phase 7 — Supabase foundation and database security

**Status: Complete**

**Goal:** Add the Supabase dependency and a reviewed server schema without changing the marketplace's runtime behavior yet.

- [x] Inspect the current marketplace implementation and preserve all unrelated worktree changes.
- [x] Verify the current official `supabase-swift` installation and API documentation before coding.
- [x] Add the official Supabase Swift package through Swift Package Manager.
- [x] Read `SUPABASE_URL` and `SUPABASE_ANON_KEY` from app configuration; never hardcode credentials.
- [x] Add a safe example configuration and ignore any local file containing real values.
- [x] Never put a Supabase service-role key in the app or repository.
- [x] Add a checked-in SQL migration that creates `listings` with:
  - UUID primary key and authenticated seller ID.
  - Copied Google Books metadata needed to render a listing independently.
  - Condition constrained to `likeNew`, `good`, or `fair`.
  - Positive integer `price_cents`.
  - Seller notes.
  - Status constrained to `available`, `reserved`, `sold`, or `removed`.
  - Creation and update timestamps with an `updated_at` trigger.
- [x] Enable Row Level Security in the migration.
- [x] Add policies allowing authenticated users to read available listings and sellers to read their own listings.
- [x] Add policies allowing users to insert only as themselves and update/delete only their own listings.
- [x] Prevent clients from transferring listing ownership.
- [x] Add the listings table to the Realtime publication in the migration or document the exact dashboard action.
- [x] Document the one-time Supabase dashboard and migration steps in this file under “Human setup.”
- [x] Verify the app builds without Supabase credentials and reports missing configuration intentionally rather than crashing.

**Stop condition:** Stop after the dependency, configuration boundary, migration, security policies, and build verification are complete. Do not implement authentication or replace local persistence in this phase.

## Phase 8 — Authentication and session lifecycle

**Status: Complete**

**Goal:** Give marketplace users stable identities before server listings are enabled.

- [x] Add an observable authentication store shared through the SwiftUI environment.
- [x] Restore the existing Supabase session on launch and respond to auth-state changes.
- [x] Add a small native SwiftUI email/password sign-up and sign-in screen.
- [x] Validate input and show useful authentication errors without exposing tokens or credentials.
- [x] Gate Buy and Sell behind authentication while leaving Home and Saved available.
- [x] Add a discoverable sign-out action in the marketplace UI.
- [x] Cancel user-specific tasks and clear user-specific marketplace state on sign-out.
- [x] Keep the auth boundary suitable for adding Sign in with Apple later without rewriting marketplace code.
- [x] Verify sign-up, sign-in, session restoration, and sign-out using a Supabase test project.
- [x] Verify the app builds.

**Stop condition:** Stop when authentication is working and verified. Marketplace listings must still use the existing local implementation until Phase 9.

## Phase 9 — Server-backed listing CRUD

**Status: Complete**

**Goal:** Replace local listing storage with secure Supabase reads and writes.

- [x] Change listing prices from `Double` to integer cents and retain USD display formatting.
- [x] Add seller ID, listing status, and server timestamps to the app listing model.
- [x] Add explicit database DTOs matching Supabase snake-case columns.
- [x] Convert DTOs to and from `Book`/`BookListing` in one mapping boundary.
- [x] Introduce a focused marketplace repository supporting:
  - Fetching available listings.
  - Fetching the authenticated seller’s listings.
  - Creating a listing.
  - Updating a listing.
  - Removing a listing.
- [x] Refactor `MarketplaceStore` to expose separate `availableListings` and `myListings` collections.
- [x] Make Sell display only the current user’s listings.
- [x] Make Buy display available listings, excluding the current seller’s own listings.
- [x] Preserve Google Books live search, book selection, notes, listing details, editing, and adaptive layouts.
- [x] Only dismiss create/edit UI after Supabase confirms the mutation.
- [x] Add loading, saving, empty, offline, error, and retry states.
- [x] Keep cart IDs in local storage and discard IDs for missing or unavailable listings.
- [x] Remove listing persistence from `UserDefaults`; do not migrate prototype listings to production automatically.
- [x] Verify create, read, edit, and remove operations with two different accounts.
- [x] Verify RLS rejects attempts to edit or remove another seller’s listing.
- [x] Verify the app builds.

**Stop condition:** Stop after secure CRUD works through explicit refreshes. Do not add Realtime subscriptions in this phase.

## Phase 10 — Realtime synchronization and recovery

**Status: In progress — implementation and iOS build complete; live two-client verification blocked on human setup**

**Goal:** Make listing changes appear on other running app instances automatically and recover cleanly from disconnects.

- [x] Subscribe to listing insert, update, and delete events using the current official Supabase Swift Realtime API.
- [x] Reconcile changes by listing UUID without duplicates.
- [x] Remove sold, removed, and deleted listings from Buy and from local carts.
- [x] Reflect edits on other devices without requiring navigation resets.
- [x] Avoid duplicate subscriptions when views reappear.
- [x] Cancel subscriptions and request tasks when users sign out or switch accounts.
- [x] Re-fetch canonical state after reconnecting and when the app becomes active.
- [x] Add pull-to-refresh to Buy and Sell as a manual recovery path.
- [x] Handle malformed events and temporary network failures without destroying currently visible data.
- [ ] Test create, edit, and remove propagation between two simulators signed into different accounts.
- [x] Verify the app builds.

**Stop condition:** Stop after Realtime and reconnect behavior are verified. Do not implement payments or server-backed orders.

## Phase 11 — Marketplace safety and release verification

**Status: Not started**

**Goal:** Remove misleading prototype behavior and validate the shared marketplace before payment work begins.

- [ ] Keep the cart local and clearly separate it from an order.
- [ ] Replace fake checkout: do not delete listings, mark them sold, or claim books are on their way.
- [ ] Show “Online checkout is not configured yet” when checkout is attempted.
- [ ] Add a code comment explaining that real checkout requires trusted server logic and payment webhooks.
- [ ] Confirm a seller cannot buy their own listing.
- [ ] Confirm stale cart items disappear when listings become unavailable.
- [ ] Check Dynamic Type, VoiceOver, dark mode, iPhone, and iPad marketplace layouts.
- [ ] Verify loading, offline, retry, sign-out, expired-session, and reconnect paths.
- [ ] Run a clean simulator build and a release build.
- [ ] Complete this two-client smoke test:
  1. Seller A signs in and publishes a listing.
  2. Buyer B sees it on another simulator.
  3. Seller A edits it and Buyer B receives the update.
  4. Buyer B cannot edit or remove it.
  5. Seller A removes it and it disappears for Buyer B.
- [ ] Record any remaining limitations below.

**Stop condition:** Stop after the shared marketplace is safe and verified. Payment implementation is a separate future roadmap.

## Human setup

Complete these actions when the corresponding phase requests them. Never commit the resulting secrets.

- [ ] Create a Supabase project in the dashboard. (Phase 7 human setup)
- [ ] Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig`, then replace the placeholders with the Google Books API key, Supabase project URL, and publishable/anon key. Keep the `$()` URL escape shown in the example. (Phase 7 human setup)
- [ ] Run `supabase/migrations/20260714000000_create_listings.sql` in the project's SQL Editor, or apply it with the Supabase CLI. It also enables `listings` in the `supabase_realtime` publication. (Phase 7 human setup)
- [x] Confirm email/password authentication is enabled before verifying Phase 8. (Confirmed through the configured project's Auth settings endpoint on 2026-07-14.)
- [x] Complete the Phase 8 live account smoke test: sign up, sign in, relaunch to confirm session restoration, add an item to the local cart, then sign out and confirm the cart is cleared. (User verified on 2026-07-14.)
- [ ] In Supabase Dashboard → Authentication → URL Configuration, add `bookworm://auth/callback` to Redirect URLs. Keep the production Site URL on an HTTPS domain; the app passes this allow-listed deep link specifically for email confirmation. Then verify a fresh confirmation link opens BookWorm and signs the user in. (Phase 8 production setup)
- [ ] Apply `supabase/migrations/20260715000000_add_listing_invalidations.sql`, which adds an ID-only Realtime invalidation feed so RLS-hidden sold, reserved, removed, and deleted listings disappear immediately for buyers. The migration also enables that table for Realtime. (Phase 10 human setup; the Supabase CLI is unavailable in this workspace.)
- [ ] Confirm both `listings` and `listing_invalidations` are enabled for Realtime before verifying Phase 10.
- [ ] Complete the Phase 10 live smoke test in two simulators: sign in as different accounts, then verify create, edit, remove, disconnect/reconnect, foreground refresh, and stale-cart removal propagate without a navigation reset. (Blocked until the Phase 10 migration is applied and test accounts are entered interactively.)
- [x] Create two test accounts for seller/buyer smoke testing. (User confirmed Phase 9 completion on 2026-07-15.)
- [x] Complete Phase 9 live verification after applying the listings migration: create/read/edit/remove with both accounts, then confirm the buyer account cannot edit or remove the seller account’s listing. (User confirmed on 2026-07-15.)

## Future roadmap — Real orders and payments

Do not implement payments as part of Phases 7–11. When the shared marketplace is stable, create a separate reviewed plan covering:

- An `orders` table with buyer and seller ownership policies.
- Atomic listing reservation to prevent two buyers purchasing one physical book.
- Stripe Connect seller onboarding.
- PaymentIntent creation in a trusted Supabase Edge Function.
- Stripe webhook verification before marking an order paid or a listing sold.
- Shipping addresses, fees, cancellations, refunds, disputes, moderation, and seller payouts.

The iOS client must never control the authoritative price, mark its own payment successful, contain Stripe secret keys, or use a Supabase service-role key.

## Later, only if needed

Consider Sign in with Apple, listing photo uploads, notifications, recommendations, comments, follows, and cross-device library synchronization only after the shared marketplace phases are complete. Do not proxy public Google Books requests solely to hide a client API key.

## Starting a new Amp thread

Use this prompt:

> Read `ROADMAP.md`, inspect the current worktree and relevant code, and implement only the next incomplete phase. Follow that phase’s goal, checklist, and stop condition. Preserve completed behavior and all unrelated worktree changes. Verify the phase with the narrowest meaningful tests and an iOS build. Update the phase status and checklist only for work actually completed, document any human setup or blocker, and stop before beginning another phase. Never commit credentials, a Supabase service-role key, Stripe secrets, or fake payment behavior.
