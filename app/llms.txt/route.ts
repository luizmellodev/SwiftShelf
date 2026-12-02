import { loadSnippets } from "@/lib/snippets-loader"
import { GITHUB_URL, SITE_DESCRIPTION, SITE_URL } from "@/lib/site"

export const dynamic = "force-static"

/** llms.txt (https://llmstxt.org): a plain-text map of the site for AI assistants and crawlers. */
export async function GET() {
  const snippets = await loadSnippets()
  const lines = [
    "# SwiftShelf",
    "",
    `> ${SITE_DESCRIPTION}`,
    "",
    `SwiftShelf is a free gallery of ${snippets.length} SwiftUI components for iOS. Each component is one self-contained snippet.swift file that uses only Apple frameworks (SwiftUI, Swift Charts, PhotosUI, MapKit), targets iOS 18 or later, and includes a #Preview. Every component page shows a live screen recording, the full source code and a copy button.`,
    "",
    "## Pages",
    "",
    `- [Library](${SITE_URL}/library): browse and search every component by tag`,
    `- [Contribute](${SITE_URL}/contribute): how to submit a component through a pull request`,
    `- [About](${SITE_URL}/about): why the project exists`,
    `- [Source on GitHub](${GITHUB_URL}): snippets live in snippets/<name>.<author>/snippet.swift`,
    "",
    "## Components",
    "",
    ...snippets.map((s) => `- [${s.title}](${SITE_URL}/snippet/${s.id}): ${s.description.replace(/\s+/g, " ").trim()}`),
    "",
  ]
  return new Response(lines.join("\n"), { headers: { "Content-Type": "text/plain; charset=utf-8" } })
}
