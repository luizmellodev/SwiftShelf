# Tasks

## Agents

- `general-purpose`: Build. Tasks 2.1-8.4, one dispatch per category group, with chassis's Build contract pasted in. No project agent covers Build work, so this is the named fallback (judgment).
- `Plan`: Review. The review step's base reviewer. It is read-only, and no project reviewer exists (judgment).

Tasks 1.1-1.4 and 9.1-9.3 run in the main session, because they share the one capture simulator and the menu file.

## 1. Try it and look

- [x] 1.1 Fix the Hero Expand Card close (`swiftshelf-app/Snippets/hero-expand-card.swift`): the navigation bar state stays constant through the close, the source frame is re-measured at close time, and header and body are clipped to one morphing shape. Verify by recording open and close in the simulator and checking a frame contact sheet: no jump after landing and no white panel below the card.
- [x] 1.2 Build Story Viewer (`story-viewer`) end to end as the bar-setter for the wave: snippet file, demo wrapper, new "Feed" menu category. Verify it builds with `xcodebuild` and that open, play, tap-next and swipe-down dismiss all work in the simulator.
- [x] 1.3 Capture `screenshot.png` and `demo.mp4` for `hero-expand-card` and `story-viewer`, add the `story-viewer` site folder with `meta.yml`, and verify `npm run validate` passes and the sizes are within limits.
- [x] 1.4 Show both to the user (demo clips plus a short note), then continue, revise or stop.

## 2. Onboarding

- [x] 2.1 Build Liquid Onboarding Pager, What's New Sheet and Permission Cards as self-contained snippets with demos under a new "Onboarding" category. Verify each builds and that its spec scenario in `real-app-components` behaves as described in the simulator.

## 3. Splash

- [x] 3.1 Build Logo Mask Reveal, Particle Assemble Splash and Mesh Wordmark Intro with replayable demos under a new "Splash" category. Verify each builds and plays through to revealed, interactive content in the simulator.

## 4. Profile

- [x] 4.1 Build Avatar Photo Picker (PhotosPicker with a code-generated sample image for the demo), Stretchy Profile Header and Inline Edit Profile under a new "Profile" category. Verify each builds and that the change-photo, scroll-collapse and edit-save scenarios work in the simulator.

## 5. Feed

- [x] 5.1 Build Masonry Zoom Grid, Reels Pager and Post Card in the "Feed" category. Verify each builds and that the zoom open/close, double-tap heart and carousel scenarios work in the simulator.

## 6. Auth

- [x] 6.1 Build Morphing Login / Sign Up, Passcode Lock and Password Strength Field under a new "Auth" category. Verify each builds and that the mode switch, invalid-shake, wrong/correct code and live-meter scenarios work in the simulator.

## 7. Commerce

- [x] 7.1 Build Fly to Cart, Payment Success and Order Tracker under a new "Commerce" category. Verify each builds and that the add-item arc, pay-to-checkmark and status-advance scenarios work in the simulator.

## 8. System, navigation and data

- [x] 8.1 Build Expanding Search Bar, Morphing Bottom Sheet and Reaction Picker in the Navigation/Controls categories. Verify each builds and that the open-search, snap-and-morph and drag-to-react scenarios work.
- [x] 8.2 Build Music Player with Tab Bar, Album Artwork Scroll Morph and Shrinking Tab Bar. Verify each builds and that the expand/collapse, tab switch, scroll-morph and compact-on-scroll scenarios work.
- [x] 8.5 Build Custom Pull to Refresh and Animated Empty States. Verify each builds and that the pull-and-release and empty-state scenarios work.
- [x] 8.3 Build Spending Dashboard and Health Trend Chart with Swift Charts only, in Feedback & Data. Verify there are no hand-drawn chart shapes (`grep` for `Path`/`Shape` used as chart marks) and that selection, scrub and range-switch work in the simulator.
- [x] 8.6 Build Chat Composer, Lyrics Scroller, Pinch Photo Grid and Now Playing Island. Verify each builds and that the send-to-bubble, line-follow, pinch and expand scenarios work.
- [x] 8.4 Merge all new demo wrappers into `Showcase/ShowcaseMenu.swift`. Verify the full app builds and every new `-demo <id>` opens with a working Back button.

## 9. Capture and publish to the site

- [x] 9.1 Capture `screenshot.png` (≤500KB) and `demo.mp4` (≤200KB, ≤5s, ≤500px) for every new component on the "SwiftShelf Capture" simulator. Verify each clip with a frame contact sheet showing the signature interaction (not a blank or static clip).
- [x] 9.2 Create `snippets/<id>.luizmellodev/` for every new component with `snippet.swift` copied from the app and a `meta.yml` (title, description, tags). Verify `npm run validate` passes with all 33 new folders plus the updated `hero-expand-card`.
- [x] 9.3 Run `npm run build` in `SwiftShelf/` and verify it succeeds and the new components appear in the library pages locally.

## 10. Revisions from the first look

- [x] 10.1 Stretchy Profile Header: the compact bar fully covers the header art (no art bleeding beside the status bar) and the Posts/Replies tabs pin below the bar instead of sliding under it. Post Card: the page dots no longer collide with the action icons.
- [x] 10.2 Shrinking Tab Bar and Music Player with Tab Bar: restyled as native Liquid Glass (`glassEffect` on iOS 26 with a material fallback).
- [x] 10.3 Morphing Bottom Sheet: rebuilt in the Apple Maps style, with a real MapKit map and a native-feeling sheet whose content morphs per detent.
- [x] 10.4 Chat Composer: the sent bubble keeps its final text size while it travels (no full-width frame that snaps). Now Playing Island: anchored to the real Dynamic Island and expands from it. Custom Pull to Refresh: no overlapping icons, plus a hidden-character style revealed by the pull.
- [x] 10.5 Rebuild, re-verify in the simulator and recapture media for every revised component; `npm run validate` and `npm run build` pass.
- [x] 10.6 Add a "New" badge: an optional `added` date in `meta.yml`, shown as a pill next to the title on library cards for 30 days and sorted first. Verify the site builds and the badge appears in the generated pages.
- [x] 10.7 Address review round 1: recompress the Morphing Bottom Sheet screenshot, make `npm run validate` check screenshot size without ImageMagick and require `demo.mp4` for snippets with an `added` date, and align design.md and proposal.md with what shipped.
- [x] 10.8 Shrinking Tab Bar shrinks in place Instagram-style (scroll-linked) instead of the native minimize; Music Player docks the mini player inline beside a minimized tab bar on scroll, Apple Music style; showcase menu shows "N new" per category and NEW on rows.
- [x] 10.9 Landing page: the headline, buttons and stats sit directly on top of the live demo grid in one opening section, replacing the split hero with the single phone showcase. Verify in the browser at phone and desktop widths and that `npm run build` passes.
