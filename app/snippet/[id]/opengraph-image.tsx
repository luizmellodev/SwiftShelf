import fs from "fs"
import path from "path"
import { ImageResponse } from "next/og"
import { loadSnippets } from "@/lib/snippets-loader"

export const alt = "SwiftUI component on SwiftShelf"
export const size = { width: 1200, height: 630 }
export const contentType = "image/png"
/** Only built components get a card; unknown ids 404 like the page itself. */
export const dynamicParams = false

export async function generateStaticParams() {
  const snippets = await loadSnippets()
  return snippets.map((s) => ({ id: s.id }))
}

/** Share card: component name and summary on the left, its real screenshot in a phone frame on the right. */
export default async function Image({ params }: { params: { id: string } }) {
  const snippet = (await loadSnippets()).find((s) => s.id === params.id)
  const title = snippet?.title ?? "SwiftUI component"
  const description = snippet?.description ?? ""
  const shotPath = path.join(process.cwd(), "snippets", params.id, "screenshot.png")
  const shot = fs.existsSync(shotPath) ? `data:image/png;base64,${fs.readFileSync(shotPath).toString("base64")}` : null
  const summary = description.length > 150 ? `${description.slice(0, 147).trimEnd()}…` : description

  return new ImageResponse(
    (
      <div
        style={{
          width: "100%",
          height: "100%",
          display: "flex",
          background: "radial-gradient(circle at 80% 20%, rgba(240,81,56,0.3), #000 60%)",
          color: "#fff",
          fontFamily: "sans-serif",
          padding: "64px 72px",
          gap: 56,
        }}
      >
        <div style={{ display: "flex", flexDirection: "column", justifyContent: "space-between", flex: 1 }}>
          <div style={{ display: "flex", fontSize: 28, fontWeight: 600, color: "#F05138" }}>SwiftShelf</div>
          <div style={{ display: "flex", flexDirection: "column", gap: 20 }}>
            <div style={{ fontSize: 68, fontWeight: 700, letterSpacing: -2, lineHeight: 1.05 }}>{title}</div>
            <div style={{ fontSize: 28, lineHeight: 1.4, color: "#a3a3a3" }}>{summary}</div>
          </div>
          <div style={{ display: "flex", fontSize: 24, color: "#8a8a8a" }}>Free SwiftUI component · one file · copy into Xcode</div>
        </div>
        {shot && (
          <div
            style={{
              display: "flex",
              width: 236,
              height: 502,
              borderRadius: 40,
              border: "6px solid #2a2a2a",
              overflow: "hidden",
              alignSelf: "center",
            }}
          >
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src={shot} width={224} height={490} style={{ objectFit: "cover" }} alt="" />
          </div>
        )}
      </div>
    ),
    size,
  )
}
