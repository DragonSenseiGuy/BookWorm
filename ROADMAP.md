# BookWorm Implementation Roadmap

This document is the source of truth for replacing the BookWorm mockup with a working app. Keep phases small: complete and verify one phase before starting the next.

## Product decisions

- The initial audience is children and young adults.
- The app calls the Google Books API directly for the first release; there is no hosted server yet.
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

## Later, only if needed

A thin hosted backend can be introduced if the app needs secret credentials, shared caching, recommendations, accounts, comments, follows, or cross-device synchronization. Do not add one solely to proxy public Google Books requests.

## Starting a new Amp thread

Use this prompt:

> Read `ROADMAP.md` and implement only the next incomplete phase. Preserve completed behavior, update the phase status and checklist when verified, and stop before beginning another phase.
