import type { MetadataRoute } from "next"
import { loadSnippets } from "@/lib/snippets-loader"
import { SITE_URL } from "@/lib/site"

export default async function sitemap(): Promise<MetadataRoute.Sitemap> {
  const snippets = await loadSnippets()
  const now = new Date()

  const pages: MetadataRoute.Sitemap = [
    { url: `${SITE_URL}/`, lastModified: now, changeFrequency: "weekly", priority: 1 },
    { url: `${SITE_URL}/library`, lastModified: now, changeFrequency: "weekly", priority: 0.9 },
    { url: `${SITE_URL}/about`, lastModified: now, changeFrequency: "monthly", priority: 0.4 },
    { url: `${SITE_URL}/contribute`, lastModified: now, changeFrequency: "monthly", priority: 0.4 },
  ]

  return [
    ...pages,
    ...snippets.map((s) => ({
      url: `${SITE_URL}/snippet/${s.id}`,
      lastModified: now,
      changeFrequency: "monthly" as const,
      priority: 0.7,
      images: [`${SITE_URL}${s.screenshot}`],
    })),
  ]
}
