# snippet-catalog Specification

## Purpose

Defines what every SwiftShelf component must ship with and the quality bar it must meet, so the library stays consistent, copy-pasteable and real-app ready.

## Requirements

### Requirement: Complete snippet package
Every component SHALL ship as a folder `snippets/<id>.luizmellodev/` containing `snippet.swift`, `meta.yml` (title, description, author, github-username, tags), `screenshot.png` and `demo.mp4`, and SHALL pass `npm run validate`.

#### Scenario: New component appears on the site
- **WHEN** a component folder with all four files is added and the site is built
- **THEN** the component is listed in the library with its screenshot, demo and code

#### Scenario: Missing file
- **WHEN** a component folder lacks `snippet.swift`, `meta.yml` or `screenshot.png`, lacks `demo.mp4` while its `meta.yml` declares an `added` date, or has invalid metadata
- **THEN** `npm run validate` reports it and the component is not considered done

### Requirement: Media size limits
Each screenshot SHALL be at most 500KB. Each demo video SHALL be at most 200KB, at most 5 seconds long and at most 500px wide, and SHALL show the component's signature interaction, not a static screen.

#### Scenario: Oversized media
- **WHEN** a captured screenshot exceeds 500KB or a demo exceeds 200KB, 5s or 500px wide
- **THEN** `npm run validate` reports it (the screenshot size check does not depend on ImageMagick), and it is recompressed or recaptured until it is within limits

### Requirement: Self-contained native code
Each `snippet.swift` SHALL compile on its own in an iOS 18+ project using only Apple system frameworks, with no image assets, no third-party packages and a working `#Preview`.

#### Scenario: Paste into a fresh project
- **WHEN** a developer pastes `snippet.swift` into a new iOS 18 SwiftUI project
- **THEN** it builds and the preview renders the component with sample data

### Requirement: Charts use Swift Charts
Any component that plots data SHALL draw the chart with Swift Charts rather than hand-drawn shapes.

#### Scenario: Data component review
- **WHEN** a component displays a chart, sparkline or plotted series
- **THEN** that chart is implemented with Swift Charts marks

### Requirement: Showcase demo
Each component SHALL have a demo in the iOS showcase app, listed under a category menu with no "Pro" distinction, and openable directly with the `-demo <id>` launch argument with a working Back button.

#### Scenario: Open from launch argument
- **WHEN** the showcase app launches with `-demo <id>`
- **THEN** the component's demo is shown on top of the category list and Back returns to it

### Requirement: Accessibility and motion
Each interactive component SHALL expose meaningful accessibility labels, provide haptic feedback on its key moments, and work in both light and dark appearance.

#### Scenario: Dark mode
- **WHEN** the device is switched to dark appearance
- **THEN** the component remains legible and visually coherent
