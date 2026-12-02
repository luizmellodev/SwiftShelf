import type { Metadata } from "next"
import { BASE_OPEN_GRAPH, DEFAULT_OG_IMAGE } from "@/lib/site"
import type { ReactNode } from "react"

export const metadata: Metadata = {
  title: "Contribute",
  description:
    "Share your SwiftUI component with the community. Open a pull request with one snippet file, a screenshot and a short recording, and CI checks the rest.",
  alternates: { canonical: "/contribute" },
  openGraph: {
    ...BASE_OPEN_GRAPH,
    title: "Contribute · SwiftShelf",
    description: "Share your SwiftUI component with the community through a pull request.",
    url: "/contribute",
    images: [DEFAULT_OG_IMAGE],
  },
}

export default function ContributeLayout({ children }: { children: ReactNode }) {
  return children
}
