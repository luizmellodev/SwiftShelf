/** Canonical site address. Set NEXT_PUBLIC_SITE_URL when moving to a custom domain. */
export const SITE_URL = (process.env.NEXT_PUBLIC_SITE_URL ?? "https://swift-shelf.vercel.app").replace(/\/$/, "")

export const SITE_NAME = "SwiftShelf"

export const SITE_DESCRIPTION =
  "Free, open-source SwiftUI components you copy into Xcode as a single file. No packages, Apple frameworks only, and every component is recorded live from the simulator."

export const SITE_KEYWORDS = [
  "SwiftUI components",
  "free SwiftUI components",
  "SwiftUI library",
  "SwiftUI animations",
  "SwiftUI UI kit",
  "iOS UI components",
  "copy paste SwiftUI",
  "open source SwiftUI",
  "Liquid Glass SwiftUI",
]

export const GITHUB_URL = "https://github.com/luizmellodev/SwiftShelf"
