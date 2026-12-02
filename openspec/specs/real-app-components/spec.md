# real-app-components Specification

## Purpose

Describes the observable behavior of SwiftShelf's real-app components: animated building blocks for onboarding, splash, profile, feed, auth, commerce, navigation and data screens that a developer can drop into a shipping app.

## Requirements

### Requirement: Liquid Onboarding Pager
The library SHALL provide an onboarding pager whose background blob morphs color and shape continuously with the swipe, whose per-page illustration assembles with staggered motion, and whose final page turns the button into "Get started".

#### Scenario: Swipe between pages
- **WHEN** the user drags from one page to the next
- **THEN** the background morphs in proportion to the drag and the next illustration assembles as it settles

### Requirement: What's New Sheet
The library SHALL provide a "What's new" sheet whose feature rows enter with a staggered reveal and whose header icon animates, dismissable with a primary button.

#### Scenario: Sheet presented
- **WHEN** the sheet is presented
- **THEN** feature rows appear one after another and the continue button dismisses it

### Requirement: Permission Cards
The library SHALL provide a stack of permission request cards (for example notifications, location, photos) that the user allows or skips. Each decision flings the card away and reveals the next with an animated illustration.

#### Scenario: Allow a permission
- **WHEN** the user taps Allow on the top card
- **THEN** the card animates away, the decision is reported through a callback and the next card comes forward

### Requirement: Logo Mask Reveal Splash
The library SHALL provide a splash whose logo draws in, then scales up as a mask that reveals the app content behind it.

#### Scenario: Launch completes
- **WHEN** the splash finishes
- **THEN** the logo mask expands past the screen edges and the underlying content is fully visible and interactive

### Requirement: Particle Assemble Splash
The library SHALL provide a splash in which scattered particles converge into the app's symbol, hold briefly, and burst outward into the app.

#### Scenario: Splash plays
- **WHEN** the splash appears
- **THEN** particles converge into the symbol and then disperse to reveal the content

### Requirement: Mesh Wordmark Intro
The library SHALL provide an intro with an animated mesh gradient background and a wordmark whose letters enter with staggered motion, then transition into the app.

#### Scenario: Intro plays
- **WHEN** the intro appears
- **THEN** the letters animate in sequence over a moving gradient and the intro hands off to the content

### Requirement: Avatar Photo Picker
The library SHALL provide a profile avatar that, when tapped, lets the user pick a photo from the system photo picker. The new photo replaces the old one with an animated reveal and an upload progress ring that resolves to a success state.

#### Scenario: Change photo
- **WHEN** the user picks a new photo
- **THEN** the new image is revealed over the old one, a progress ring completes and a success indicator appears

#### Scenario: Cancel picking
- **WHEN** the user dismisses the picker without choosing
- **THEN** the current avatar is unchanged

### Requirement: Stretchy Profile Header
The library SHALL provide a profile header that stretches when pulled down and collapses on scroll, with the avatar shrinking into a compact title bar.

#### Scenario: Scroll up
- **WHEN** the user scrolls the profile content up
- **THEN** the header collapses smoothly and the avatar and name settle into a compact bar

### Requirement: Inline Edit Profile
The library SHALL provide profile fields that morph from read-only rows into editable fields in place, and back on save with a confirmation animation.

#### Scenario: Edit and save
- **WHEN** the user taps Edit, changes a field and taps Save
- **THEN** rows morph into fields, then back into rows showing the new value with a confirmation

### Requirement: Story Viewer
The library SHALL provide a row of story avatars that opens a full-screen viewer with a zoom transition from the tapped avatar. The viewer has segmented progress bars, tap to go forward or back, a 3D turn between users and swipe-down to dismiss back into the avatar.

#### Scenario: Open and dismiss
- **WHEN** the user taps an avatar, then swipes down
- **THEN** the viewer zooms out of that avatar, plays the story, and zooms back into the same avatar on dismiss

### Requirement: Masonry Zoom Grid
The library SHALL provide a two-column masonry grid of varied-height cards that open into a detail view with a zoom transition from the tapped card.

#### Scenario: Open a card
- **WHEN** the user taps a card
- **THEN** the detail zooms out of that card and closes back into it

### Requirement: Reels Pager
The library SHALL provide a vertical full-screen pager in which a double-tap anywhere bursts a heart at the touch point and likes the item, with an animated like count.

#### Scenario: Double-tap like
- **WHEN** the user double-taps a reel
- **THEN** a heart bursts at the touch location and the like count increments with animation

### Requirement: Post Card
The library SHALL provide a social post card with a swipeable image carousel and page dots, double-tap to like, an animated like button and counters.

#### Scenario: Like via double-tap
- **WHEN** the user double-taps the post image
- **THEN** a heart animates over the image and the like button fills

### Requirement: Morphing Login and Sign Up
The library SHALL provide one auth form that morphs between Log in and Sign up, inserting or removing fields with animation. It shakes on invalid input and the submit button morphs through loading to success.

#### Scenario: Switch mode
- **WHEN** the user switches from Log in to Sign up
- **THEN** the extra fields animate in and the title and button morph to the new mode

#### Scenario: Invalid submit
- **WHEN** the user submits with an invalid field
- **THEN** the form shakes, the field is highlighted and an error haptic plays

### Requirement: Passcode Lock
The library SHALL provide a passcode screen with a numeric keypad and filling dots. A wrong code shakes and clears, and a correct code plays an unlock animation and reports success.

#### Scenario: Wrong code
- **WHEN** the user enters an incorrect full code
- **THEN** the dots shake, an error haptic plays and the entry resets

#### Scenario: Correct code
- **WHEN** the user enters the correct code
- **THEN** an unlock animation plays and a success callback fires

### Requirement: Password Strength Field
The library SHALL provide a password field with a live strength meter and a checklist of rules that tick with animation as each rule is met.

#### Scenario: Typing a password
- **WHEN** the user types characters that satisfy more rules
- **THEN** the meter grows and changes color and the matching rules animate to checked

### Requirement: Fly to Cart
The library SHALL provide an add-to-cart interaction in which the product image flies along an arc into the cart icon, which bounces and increments its badge.

#### Scenario: Add item
- **WHEN** the user taps Add to cart
- **THEN** a copy of the image arcs into the cart icon and the badge count increments with a bounce

### Requirement: Payment Success
The library SHALL provide a payment confirmation in which the pay button morphs into a spinner, then into an animated checkmark, and a receipt slides out with the amount.

#### Scenario: Payment completes
- **WHEN** the user confirms the payment
- **THEN** the button shows progress, resolves into a checkmark with a success haptic, and the receipt appears

### Requirement: Order Tracker
The library SHALL provide a delivery tracker with steps that fill progressively, an animated route line with a moving courier marker, and an ETA that updates.

#### Scenario: Status advances
- **WHEN** the order moves to the next status
- **THEN** the step fills with animation, the marker advances along the route and the ETA updates

### Requirement: Expanding Search Bar
The library SHALL provide a search icon that morphs into a focused search field, with recent searches dropping in below and a cancel action that morphs it back.

#### Scenario: Open search
- **WHEN** the user taps the search icon
- **THEN** it expands into a focused field and recent items animate in

### Requirement: Morphing Bottom Sheet
The library SHALL provide a draggable bottom sheet with multiple snap heights whose content morphs to a different layout at each height.

#### Scenario: Drag to a larger height
- **WHEN** the user drags the sheet past a snap threshold and releases
- **THEN** it springs to that height and its content transitions to that height's layout

### Requirement: Reaction Picker
The library SHALL provide a long-press reaction bar over a message. Reactions scale up under the finger while dragging, and the chosen one flies onto the message.

#### Scenario: Pick a reaction by dragging
- **WHEN** the user long-presses a message, drags across reactions and releases on one
- **THEN** the hovered reaction magnifies during the drag and the released one attaches to the message

### Requirement: Music Player with Tab Bar
The library SHALL provide a music-app shell: a custom tab bar with a mini player docked above it (or inline beside the minimized tab bar while scrolling down) that expands into a full-screen player, the artwork growing continuously from the mini player into place, and collapses back by dragging down.

#### Scenario: Expand and collapse
- **WHEN** the user taps the mini player, then drags the full player down
- **THEN** the artwork grows into the full layout and shrinks back into the mini player in its current dock

#### Scenario: Switch tabs
- **WHEN** the user taps another tab
- **THEN** the selection indicator moves with animation and the mini player stays docked

#### Scenario: Scroll docks the mini player inline
- **WHEN** the user scrolls the tab content down, then back up
- **THEN** the tab bar minimizes to a single glass circle and the mini player docks beside it in the same row, then both return to the resting layout; expanding from the docked state grows the artwork from the inline mini player

### Requirement: Album Artwork Scroll Morph
The library SHALL provide an album or playlist header whose large artwork shrinks continuously as the list scrolls and lands as a small thumbnail in the top bar, reversing when scrolled back.

#### Scenario: Scroll the list
- **WHEN** the user scrolls the track list up
- **THEN** the artwork shrinks and moves in proportion to the scroll until it rests as the top bar thumbnail

### Requirement: Shrinking Tab Bar
The library SHALL provide a tab bar that compacts while the user scrolls content down (smaller height, labels hidden) and restores when they scroll up or reach the top.

#### Scenario: Scroll down then up
- **WHEN** the user scrolls the content down, then up
- **THEN** the tab bar compacts with animation, then returns to full size

### Requirement: Chat Composer
The library SHALL provide a chat screen whose input grows with its text and whose send button morphs in when there is text. A sent message travels from the input into the thread as a bubble, and a typing indicator animates for the reply.

#### Scenario: Send a message
- **WHEN** the user types text and taps send
- **THEN** the text moves from the composer into a new bubble at the bottom of the thread, the input resets and a typing indicator appears

### Requirement: Lyrics Scroller
The library SHALL provide time-synced lyrics in which the current line is emphasized, other lines are dimmed and blurred by distance, and the list scrolls smoothly to keep the current line in place. Tapping a line seeks to it.

#### Scenario: Playback advances
- **WHEN** the playback time reaches the next line
- **THEN** that line becomes emphasized and the list scrolls it into the focus position

### Requirement: Pinch Photo Grid
The library SHALL provide a photo grid where pinching changes the column count continuously, with every tile morphing to its new position and size around the pinch point. Tapping a tile opens it with a zoom.

#### Scenario: Pinch in
- **WHEN** the user pinches outward on the grid
- **THEN** the column count decreases and tiles morph smoothly to larger positions anchored near the pinch

### Requirement: Now Playing Island
The library SHALL provide a compact pill at the top of the screen showing playback activity that expands with a spring into a larger panel with artwork and controls, and collapses back on tap outside.

#### Scenario: Expand the island
- **WHEN** the user taps the compact pill
- **THEN** it morphs into the expanded panel with controls, and tapping outside morphs it back

### Requirement: Custom Pull to Refresh
The library SHALL provide a list with a custom pull-to-refresh indicator that animates in proportion to the pull distance and runs a refresh animation until the async refresh finishes.

#### Scenario: Pull and release
- **WHEN** the user pulls past the threshold and releases
- **THEN** the indicator plays its refresh animation until the async refresh completes, then settles

### Requirement: Animated Empty States
The library SHALL provide a set of empty states (for example no results, offline, inbox zero) with a looping illustration built from symbols, a title, a message and an action.

#### Scenario: Empty list
- **WHEN** a screen has no content to show
- **THEN** the empty state displays its animated illustration and an action button

### Requirement: Spending Dashboard
The library SHALL provide a spending summary with a donut chart of categories and a bar chart over time. Selecting a category or bar highlights it and updates the headline total with animation.

#### Scenario: Select a category
- **WHEN** the user taps or drags over a donut sector
- **THEN** the sector is emphasized and the headline shows that category's amount

### Requirement: Health Trend Chart
The library SHALL provide a line and area trend chart with a scrub gesture that shows the value under the finger, plus a range switch (week, month, year) that animates the chart to the new data.

#### Scenario: Scrub
- **WHEN** the user drags across the chart
- **THEN** a marker follows the finger and shows the value at that point

#### Scenario: Change range
- **WHEN** the user switches from Week to Month
- **THEN** the chart animates to the month data and the axis updates
