# Proposal

## Why

**Rigor:** orchestrated. **Oversight:** autonomous. **Delivery:** merged.
**Branch:** `seo-basics`.

SwiftShelf doesn't show up when people search Google or ask an AI assistant for "free SwiftUI components". The live site has page titles and server-rendered pages, but no sitemap, no robots.txt, no canonical URLs, no share images and no structured data, so search engines have no list of the 83 component pages and links shared on social apps show no card. Only the About page is indexed today.

This change was built first as a quick build and is recorded here as a spec of what was built.

## What Changes

- Serve a `sitemap.xml` that lists the home, library, about and contribute pages and every component page, with each component's screenshot.
- Serve a `robots.txt` that allows crawling and points to the sitemap.
- Give every page a canonical URL on the production address, plus its own title, description and Open Graph / Twitter tags.
- Generate a share image (1200×630) for the site and one per component, showing the component's name, a short summary and its screenshot.
- Add schema.org structured data: the home page as a collection listing every component, and each component page as Swift source code with a breadcrumb.
- Serve an `llms.txt` that summarizes the site and lists every component for AI assistants.
- The production address is set in one place and can be overridden with `NEXT_PUBLIC_SITE_URL` for a future custom domain.

## Capabilities

### New Capabilities
- `site-discoverability`: How the site tells search engines, social apps and AI assistants what it contains.

### Modified Capabilities
- None.

## Impact

- **Site repo (`SwiftShelf/`):** new `app/robots.ts`, `app/sitemap.ts`, `app/llms.txt/route.ts`, `app/opengraph-image.tsx`, `app/snippet/[id]/opengraph-image.tsx`, `app/contribute/layout.tsx`, `lib/site.ts`, `components/json-ld.tsx`; metadata added to the home, library, about and snippet pages and the root layout. All output is generated at build time.
- **Not included:** a license claim (the repo has no LICENSE file) and video structured data (it needs real upload dates). Submitting the sitemap to Google Search Console is a manual step for the site owner.
- **Dependencies:** none added.
