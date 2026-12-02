import type { Metadata } from "next"
import { notFound } from "next/navigation"
import { loadSnippets } from "@/lib/snippets-loader"
import { SnippetDetailClient } from "./snippet-detail-client"
import { JsonLd } from "@/components/json-ld"
import { SITE_NAME, SITE_URL } from "@/lib/site"

export async function generateStaticParams() {
  const snippets = await loadSnippets()
  return snippets.map((snippet) => ({
    id: snippet.id,
  }))
}

export async function generateMetadata({ params }: { params: { id: string } }): Promise<Metadata> {
  const snippets = await loadSnippets()
  const snippet = snippets.find((s) => s.id === params.id)
  if (!snippet) return {}
  const path = `/snippet/${snippet.id}`
  return {
    title: `${snippet.title} · SwiftUI component`,
    description: snippet.description,
    keywords: [snippet.title, "SwiftUI", "SwiftUI component", ...snippet.tags],
    alternates: { canonical: path },
    openGraph: {
      type: "article",
      siteName: SITE_NAME,
      locale: "en_US",
      title: `${snippet.title} · SwiftUI component`,
      description: snippet.description,
      url: path,
    },
    twitter: { card: "summary_large_image", title: `${snippet.title} · SwiftUI component`, description: snippet.description },
  }
}

export default async function SnippetDetailPage({ params }: { params: { id: string } }) {
  const snippets = await loadSnippets()
  const index = snippets.findIndex((s) => s.id === params.id)

  if (index === -1) {
    notFound()
  }

  const snippet = snippets[index]
  const neighbour = (offset: number) => {
    const s = snippets[(index + offset + snippets.length) % snippets.length]
    return { id: s.id, title: s.title }
  }

  const url = `${SITE_URL}/snippet/${snippet.id}`
  const structuredData = {
    "@context": "https://schema.org",
    "@graph": [
      {
        "@type": "SoftwareSourceCode",
        name: snippet.title,
        description: snippet.description,
        url,
        image: `${SITE_URL}${snippet.screenshot}`,
        programmingLanguage: "Swift",
        runtimePlatform: "iOS",
        keywords: ["SwiftUI", ...snippet.tags].join(", "),
        isAccessibleForFree: true,
        author: { "@type": "Person", name: snippet.author, url: `https://github.com/${snippet.githubUsername}` },
      },
      {
        "@type": "BreadcrumbList",
        itemListElement: [
          { "@type": "ListItem", position: 1, name: "Library", item: `${SITE_URL}/library` },
          { "@type": "ListItem", position: 2, name: snippet.title, item: url },
        ],
      },
    ],
  }

  return (
    <>
      <JsonLd data={structuredData} />
      <SnippetDetailClient snippet={snippet} prev={neighbour(-1)} next={neighbour(1)} />
    </>
  )
}
