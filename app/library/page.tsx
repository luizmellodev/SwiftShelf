import type { Metadata } from "next"
import { LibraryClient } from "./library-client"
import { loadSnippets } from "@/lib/snippets-loader"

export const metadata: Metadata = {
  title: "Library",
  description: "Browse every free SwiftUI component by tag or name. Each one is a single file you paste into Xcode, with a live recording of how it moves.",
  alternates: { canonical: "/library" },
  openGraph: { title: "Library · SwiftShelf", description: "Browse every free SwiftUI component by tag or name. Each one is a single file you paste into Xcode, with a live recording of how it moves.", url: "/library", images: ["/opengraph-image"] },
}


export default async function LibraryPage() {
  const snippets = await loadSnippets()

  return <LibraryClient snippets={snippets} />
}
