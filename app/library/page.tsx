import type { Metadata } from "next"
import { BASE_OPEN_GRAPH, DEFAULT_OG_IMAGE } from "@/lib/site"
import { LibraryClient } from "./library-client"
import { loadSnippets } from "@/lib/snippets-loader"

export const metadata: Metadata = {
  title: "Library",
  description: "Browse every free SwiftUI component by tag or name. Each one is a single file you paste into Xcode, with a live recording of how it moves.",
  alternates: { canonical: "/library" },
  openGraph: {
    ...BASE_OPEN_GRAPH, title: "Library · SwiftShelf", description: "Browse every free SwiftUI component by tag or name. Each one is a single file you paste into Xcode, with a live recording of how it moves.", url: "/library", images: [DEFAULT_OG_IMAGE] },
}


export default async function LibraryPage() {
  const snippets = await loadSnippets()

  return <LibraryClient snippets={snippets} />
}
