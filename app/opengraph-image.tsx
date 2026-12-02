import { ImageResponse } from "next/og"
import { loadSnippets } from "@/lib/snippets-loader"

export const alt = "SwiftShelf: free SwiftUI components"
export const size = { width: 1200, height: 630 }
export const contentType = "image/png"

export default async function Image() {
  const count = (await loadSnippets()).length
  return new ImageResponse(
    (
      <div
        style={{
          width: "100%",
          height: "100%",
          display: "flex",
          flexDirection: "column",
          justifyContent: "space-between",
          padding: 72,
          background: "radial-gradient(circle at 85% 15%, rgba(240,81,56,0.35), #000 55%)",
          color: "#fff",
          fontFamily: "sans-serif",
        }}
      >
        <div style={{ display: "flex", alignItems: "center", gap: 18, fontSize: 34, fontWeight: 600 }}>
          <div
            style={{
              width: 56,
              height: 56,
              borderRadius: 14,
              background: "#F05138",
              display: "flex",
              alignItems: "flex-end",
              justifyContent: "center",
              gap: 6,
              paddingBottom: 12,
            }}
          >
            <div style={{ width: 8, height: 22, borderRadius: 3, background: "#fff" }} />
            <div style={{ width: 8, height: 28, borderRadius: 3, background: "#fff" }} />
            <div style={{ width: 8, height: 18, borderRadius: 3, background: "#fff" }} />
          </div>
          SwiftShelf
        </div>
        <div style={{ display: "flex", flexDirection: "column" }}>
          <div style={{ fontSize: 84, fontWeight: 700, letterSpacing: -3, lineHeight: 1.02 }}>Ship beautiful iOS apps,</div>
          <div style={{ fontSize: 84, fontWeight: 700, letterSpacing: -3, lineHeight: 1.02, color: "#8a8a8a" }}>
            one file at a time.
          </div>
        </div>
        <div style={{ display: "flex", gap: 40, fontSize: 28, color: "#a3a3a3" }}>
          <span>{count} free SwiftUI components</span>
          <span>0 dependencies</span>
          <span>Recorded live</span>
        </div>
      </div>
    ),
    size,
  )
}
