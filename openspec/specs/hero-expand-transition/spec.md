# hero-expand-transition Specification

## Purpose

Defines how the Hero Expand Card opens into its detail and closes back into the feed, so the flagship transition is continuous in both directions.

## Requirements

### Requirement: Continuous open
Tapping a card SHALL expand it from its exact on-screen frame into the full-screen detail in one continuous spring, with the feed dimming behind it.

#### Scenario: Open a card
- **WHEN** the user taps a card in the feed
- **THEN** the card grows from its current position and size into the detail with no jump or flash

### Requirement: Close lands in place
Closing the detail, by the close button or by pulling down, SHALL shrink it back to the card's exact current frame in the feed. Nothing may shift after the animation ends.

#### Scenario: Close with the button
- **WHEN** the user taps the close button
- **THEN** the detail shrinks into the card's slot and, after the animation ends, no element of the feed or navigation bar moves

#### Scenario: Close by pulling down
- **WHEN** the user pulls the detail down past the dismiss threshold
- **THEN** it shrinks into the card's slot with the same landing behavior

### Requirement: No leftover surfaces
During the close animation, no part of the detail (body background, text panel or shadow) SHALL extend outside the shrinking card's shape.

#### Scenario: Mid-close frame
- **WHEN** any frame of the close animation is inspected
- **THEN** only the card shape is visible above the feed, with no stray white panel below it
