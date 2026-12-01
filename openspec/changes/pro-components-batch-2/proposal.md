# Proposal

## Why

**Rigor:** orchestrated. **Oversight:** milestone. **Delivery:** merged.
**Branch:** `pro-components-batch-2`.

SwiftShelf has 50 snippets. The ones people love are the "wow" pieces that look like a real app: Hero Expand Card, Hold to Confirm, Bank Card Flip, Card Feed Zoom, Morphing Controls. Decorative or low-utility pieces like Magnetic Dock and Notification Stack land less well. The library needs a second wave of 20-30 components that someone would actually drop into a shipping app, such as onboarding, splash, profile, feed, auth, commerce and data. They should all be built to the same native-SwiftUI, animated, mobile-first bar. Separately, the Hero Expand Card's close animation visibly jumps at the end, which undercuts the library's flagship transition.

## What Changes

- Add **33 new components**, grouped by the real-app moment they serve. Each ships as a site snippet (`snippet.swift`, `meta.yml`, `screenshot.png`, `demo.mp4`) and as a demo in the iOS showcase app.
  - **Onboarding (3):** Liquid Onboarding Pager, What's New Sheet, Permission Cards.
  - **Splash (3):** Logo Mask Reveal, Particle Assemble Splash, Mesh Wordmark Intro.
  - **Profile (3):** Avatar Photo Picker (animated photo swap), Stretchy Profile Header, Inline Edit Profile.
  - **Feed (4):** Story Viewer, Masonry Zoom Grid, Reels Pager, Post Card (double-tap like, image carousel).
  - **Auth (3):** Morphing Login / Sign Up, Passcode Lock, Password Strength Field.
  - **Commerce (3):** Fly-to-Cart, Payment Success, Order Tracker.
  - **System and Navigation (8):** Expanding Search Bar, Morphing Bottom Sheet, Reaction Picker, Music Player with Tab Bar (mini player expanding to full screen), Album Artwork Scroll Morph, Shrinking Tab Bar, Custom Pull to Refresh, Animated Empty States.
  - **Inspired by Apple apps (4):** Chat Composer, Lyrics Scroller, Pinch Photo Grid, Now Playing Island.
  - **Data, built on Swift Charts only (2):** Spending Dashboard (donut + bars with selection), Health Trend Chart (scrub + range switch).
- **Fix the Hero Expand Card close.** The card must shrink back into its exact place in the feed, with no jump when the navigation bar returns and no leftover white panel.
- **Add new showcase menu categories** (Onboarding, Splash, Profile, Feed, Auth, Commerce) alongside the existing ones, with no "Pro" labelling.
- No existing component is removed in this change. Whether to retire Magnetic Dock and Notification Stack is an open question in `design.md`.

## Capabilities

### New Capabilities
- `snippet-catalog`: What every SwiftShelf component must ship with (code, metadata, media within size limits, showcase demo) and the quality bar it must meet (native SwiftUI, iOS 18+, no third-party dependencies, real-app use, accessibility, Swift Charts for charts).
- `real-app-components`: The behavior of each component in this wave, by category.
- `hero-expand-transition`: How the Hero Expand Card opens and closes, including landing in place on close.

### Modified Capabilities
- None. There are no existing specs in this project.

## Impact

- **Site repo (`SwiftShelf/`, git):** 33 new `snippets/<id>.luizmellodev/` folders, plus an updated `hero-expand-card` snippet and demo. Snippets are discovered from folders at build time. One small site change: an optional `added` date in `meta.yml` shows a "New" pill on library cards for 30 days and sorts those snippets first.
- **Showcase app (`../swiftshelf-app/`, not under git):** new `Snippets/*.swift` files, demo wrappers, and `ShowcaseMenu.swift` categories. These edits sit outside this repo, so they stay local.
- **Assets:** screenshots must be ≤500KB and videos ≤200KB, ≤5s, ≤500px wide, captured on the dedicated "SwiftShelf Capture" simulator.
- **Dependencies:** none added. SwiftUI, Swift Charts, PhotosUI and MapKit (Morphing Bottom Sheet) are system frameworks.
