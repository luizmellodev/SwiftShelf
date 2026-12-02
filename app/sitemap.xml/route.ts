import { loadSnippets } from "@/lib/snippets-loader"
import { SITE_URL } from "@/lib/site"

export const dynamic = "force-static"

const escapeXml = (value: string) =>
  value.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;")

/**
 * Hand-written so component entries can carry their screenshot as an image sitemap entry;
 * Next 14's built-in sitemap drops the `images` field.
 */
export async function GET() {
  const snippets = await loadSnippets()
  const pages = ["/", "/library", "/about", "/contribute"].map(
    (path) => `  <url><loc>${escapeXml(`${SITE_URL}${path}`)}</loc></url>`,
  )
  const components = snippets.map(
    (s) =>
      `  <url><loc>${escapeXml(`${SITE_URL}/snippet/${s.id}`)}</loc><image:image><image:loc>${escapeXml(
        `${SITE_URL}${s.screenshot}`,
      )}</image:loc></image:image></url>`,
  )
  const xml = [
    '<?xml version="1.0" encoding="UTF-8"?>',
    '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:image="http://www.google.com/schemas/sitemap-image/1.1">',
    ...pages,
    ...components,
    "</urlset>",
    "",
  ].join("\n")
  return new Response(xml, { headers: { "Content-Type": "application/xml; charset=utf-8" } })
}
