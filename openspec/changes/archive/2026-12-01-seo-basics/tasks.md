# Tasks

## Agents

- `Plan`: Review. The review step's base reviewer. It is read-only, and no project reviewer exists (judgment).

The build was done inline as a quick build before this change was recorded.

## 1. Built

- [x] 1.1 Add the sitemap, robots file, per-page canonical metadata, share images, structured data and llms.txt described in `specs/site-discoverability`.

## 2. Check

- [x] 2.1 Run `npm run build`, serve the production build, and verify `/robots.txt`, `/sitemap.xml` (87 URLs), `/llms.txt`, canonical and `og:url`/`og:image` on the home, library, about, contribute and a component page, JSON-LD on the home and component pages, and that both share images render at 1200×630.
- [x] 2.2 Address review round 1: write the sitemap by hand so component entries carry their screenshot (Next 14 drops `images`), let each page's own title and description reach its X card, share Open Graph defaults and the default image across pages, drop the robots `Host` line and build-time `lastmod`, 404 share images for unknown ids, and treat an empty `NEXT_PUBLIC_SITE_URL` as unset. Verify `npx tsc --noEmit` and `npm run build` pass, the sitemap has 87 URLs and 83 `image:loc`, and twitter:title matches each page.
