import type { Metadata } from "next"
import type { ReactNode } from "react"

export const metadata: Metadata = {
  title: "Contribute",
  description:
    "Share your SwiftUI component with the community. Open a pull request with one snippet file, a screenshot and a short recording, and CI checks the rest.",
  alternates: { canonical: "/contribute" },
  openGraph: {
    title: "Contribute · SwiftShelf",
    description: "Share your SwiftUI component with the community through a pull request.",
    url: "/contribute",
  },
}

export default function ContributeLayout({ children }: { children: ReactNode }) {
  return children
}
