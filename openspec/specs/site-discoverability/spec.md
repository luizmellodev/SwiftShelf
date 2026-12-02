# site-discoverability Specification

## Purpose

Describes how SwiftShelf exposes its pages to search engines, social apps and AI assistants.

## Requirements

### Requirement: Sitemap
The site SHALL serve `/sitemap.xml` listing the home, library, about and contribute pages and one entry per component page, each using the production address. Component entries SHALL include the component's screenshot.

#### Scenario: Crawler reads the sitemap
- **WHEN** a crawler requests `/sitemap.xml`
- **THEN** it receives XML with one URL for each of the four site pages and each component, all on the production address

### Requirement: Robots file
The site SHALL serve `/robots.txt` that allows all crawlers and points to the sitemap.

#### Scenario: Crawler reads robots
- **WHEN** a crawler requests `/robots.txt`
- **THEN** crawling is allowed and the sitemap URL is listed

### Requirement: Canonical page metadata
Every page SHALL declare its own canonical URL on the production address, a page-specific title and description, and Open Graph tags whose URL matches the canonical. The production address SHALL be overridable through configuration.

#### Scenario: Component page metadata
- **WHEN** a component page is rendered
- **THEN** its canonical and `og:url` point to that component's own URL, and its title names the component

#### Scenario: Page without its own share card
- **WHEN** the library, about or contribute page is rendered
- **THEN** its canonical points to that page, not to the home page

### Requirement: Share images
The site SHALL provide a 1200×630 share image for the site and one per component. A component's image SHALL show its name, a summary of its description and its screenshot. Every page SHALL reference a share image in its Open Graph tags.

#### Scenario: Sharing a component link
- **WHEN** a component URL is shared in a social or chat app
- **THEN** the card shows that component's generated image with its name and screenshot

### Requirement: Structured data
The home page SHALL include schema.org data describing the site and a list of every component. Each component page SHALL include schema.org data describing it as free Swift source code for iOS, with its name, description, screenshot, author and a breadcrumb back to the library. Structured data SHALL NOT claim facts the project doesn't state, such as a license.

#### Scenario: Component structured data
- **WHEN** a component page is parsed for structured data
- **THEN** it describes Swift source code with that component's name and author, and a breadcrumb Library → component

### Requirement: llms.txt
The site SHALL serve `/llms.txt` as plain text that summarizes SwiftShelf and lists every component with its page URL and description.

#### Scenario: AI assistant reads llms.txt
- **WHEN** a client requests `/llms.txt`
- **THEN** it receives plain text with a summary, the main pages and one line per component
