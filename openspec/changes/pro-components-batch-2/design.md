# Design

## Context

- The site (`SwiftShelf/`, Next.js) discovers snippets from `snippets/<id>.luizmellodev/` at build time. Adding a component means adding a folder; no site code changes.
- The showcase app (`../swiftshelf-app/`, Xcode 26.2, iOS 26.2 target, Swift 5 mode, file-system synchronized groups) holds the source of truth for each component in `swiftshelf-app/Snippets/<id>.swift`. Demo wrappers conform to `ShowcaseTemplate` and are listed in `Showcase/ShowcaseMenu.swift`. The app folder is not under git.
- Capture runs on the dedicated "SwiftShelf Capture" simulator (UDID `1426CC0B-4096-4C21-8CBA-C624F877A418`) with the existing capture scripts (launch with `-demo <id>`, record, convert to ≤200KB mp4, screenshot ≤500KB). Other projects share CoreSimulator, so launches can be slow. Scripts must wait for app content before gesturing.
- **Hero close bug (observed in the current `demo.mp4`):** the detail hides the navigation bar while open. On close, the morph targets the card frame measured while the bar is hidden, so the card lands a few points high. When `selectedID` clears, the bar returns and the whole feed jumps down. The detail's white body is also a separate layer that trails below the card while shrinking.

## Goals / Non-Goals

**Goals:**
- Each component is built to the bar of the favourites (Hero Expand Card, Hold to Confirm, Bank Card Flip, Card Feed Zoom, Morphing Controls): one signature interaction, spring physics, haptics, polish in light and dark.
- Components are realistic: sample data that looks like a real app, public `init` parameters for content and callbacks, sensible defaults.

**Non-Goals:**
- No changes to site layout. The only site code change is the "New" badge (an optional `added` date in `meta.yml`), plus validator checks for screenshot size and for `demo.mp4` on snippets with an `added` date.
- No real networking, auth backends or payment processing. Callbacks and simulated async only.
- No brand imitation. Copy, logos and colors are generic.

## Decisions

1. **One file per component, app first, then copy to site.** Each component is written in `swiftshelf-app/Snippets/<id>.swift` (self-contained, `#Preview` included), built and checked in the simulator, then copied verbatim to `snippets/<id>.luizmellodev/snippet.swift`. *Alternative:* author in the site and import into the app. Rejected because only the app can compile and capture.
2. **Prefer native transition APIs.** Story Viewer, Masonry Zoom Grid and similar use `matchedTransitionSource` + `.navigationTransition(.zoom)` (iOS 18) where it fits, as Card Feed Zoom does. A custom geometry morph is reserved for cases the native zoom can't express: the mini-to-full player inside one screen, and the Hero Expand Card. *Alternative:* `matchedGeometryEffect` everywhere. Rejected, since it proved unreliable for the hero in the previous wave.
3. **Hero close fix: stop hiding the navigation bar mid-flight, and clip everything to one shape.** Hide the bar as the open starts and compensate the feed with `safeAreaPadding` equal to the bar height, so the feed doesn't shift; restore the bar before the close spring starts, then wait one short beat (60 ms) so the live source frame (`onGeometryChange`) is re-measured with the bar back. Re-measure the source frame in the same coordinate space at close time. Render the detail's header and body inside a single container clipped by the morphing rounded rectangle, so nothing trails below. Validate frame by frame on the recaptured demo. *Alternative:* switch the hero to the native zoom transition. Kept as a fallback, because it would make Hero Expand Card a near-duplicate of Card Feed Zoom.
4. **Swift Charts only for data.** Spending Dashboard uses `SectorMark` with `chartAngleSelection` and `BarMark` with `chartXSelection`. Health Trend Chart uses `LineMark` + `AreaMark` + `RuleMark` with `chartXSelection`, and animates domain changes with `withAnimation` on the data set.
5. **Photos via PhotosUI.** Avatar Photo Picker uses `PhotosPicker` and `Transferable` image loading, with a bundled-free fallback (a gradient monogram) so the preview works without photos. The capture shows a picked sample image produced in code.
6. **Showcase categories.** New menu groups are Onboarding, Splash, Profile, Feed, Auth and Commerce. A "Music & Chat" group holds the Apple-app-inspired pieces (music player, artwork morph, lyrics, island, chat, reactions). Other system items go into the existing Navigation group, and charts into Feedback & Data. Categories with new components show a "N new" count, and new rows show a NEW pill.
7. **Work in parallel batches by category.** Categories are independent files, so each can be built by a separate subagent. The menu file and the capture simulator are shared, so menu edits are merged at the end and captures run sequentially on the one simulator.

## Risks / Trade-offs
- ["New" is computed at build time] → the site is statically generated, so the badge clears on the first deploy after its 30-day window, not on the exact day. Acceptable for a library that deploys often.

- [27 components is a lot of surface; quality may drop toward the end] → Build in category batches, review each batch in the simulator against the "favourites" bar before moving on, and cut weak ones rather than ship them.
- [Demo videos over 200KB for busy animations such as particles and mesh] → Use the existing shrink/convert pipeline (CRF, 400px wide, shorter clip). Simplify the capture moment if needed.
- [Simulator contention with other projects causes blank or short recordings] → The capture script waits for the recorder and app content, and every clip is checked with a contact sheet before it is accepted.
- [The PhotosPicker UI can't be scripted in captures] → Show the after-pick animation with a code-generated sample image triggered from the demo wrapper.
- [App changes are not versioned] → The site repo holds the final `snippet.swift` copies, which are the durable record.

## Open Questions

- Should Magnetic Dock and Notification Stack be retired from the site and app? The user called them low-value. This doesn't affect the new work and can be decided after the wave ships.

