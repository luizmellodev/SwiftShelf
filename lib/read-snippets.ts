import fs from "fs"
import path from "path"
import yaml from "js-yaml"

export interface Snippet {
  id: string
  title: string
  author: string
  githubUsername: string
  tags: string[]
  description: string
  screenshot: string
  code: string
  hasVideo?: boolean
  videoUrl?: string
  /** True for 30 days after the meta.yml `added` date. */
  isNew?: boolean
}

export async function getSnippets(): Promise<Snippet[]> {
  const snippetsDir = path.join(process.cwd(), "snippets")

  try {
    if (!fs.existsSync(snippetsDir)) {
      console.warn("Snippets directory not found, using fallback data")
      return []
    }

    const folders = fs.readdirSync(snippetsDir)
    const snippets: Snippet[] = []

    for (const folder of folders) {
      const folderPath = path.join(snippetsDir, folder)

      if (!fs.statSync(folderPath).isDirectory()) continue

      const metaPath = path.join(folderPath, "meta.yml")
      const snippetPath = path.join(folderPath, "snippet.swift")
      const screenshotPath = path.join(folderPath, "screenshot.png")

      if (!fs.existsSync(metaPath) || !fs.existsSync(snippetPath) || !fs.existsSync(screenshotPath)) {
        console.warn(`Skipping ${folder}: missing required files`)
        continue
      }

      const metaContent = fs.readFileSync(metaPath, "utf-8")
      const meta = yaml.load(metaContent) as {
        title: string
        author: string
        'github-username': string
        description: string
        tags: string[]
        added?: string | Date
      }

      const code = fs.readFileSync(snippetPath, "utf-8")
      
      // Check if video exists (demo.mp4, video.mov, or video.mp4)
      const demoMp4Path = path.join(folderPath, "demo.mp4")
      const videoMovPath = path.join(folderPath, "video.mov")
      const videoMp4Path = path.join(folderPath, "video.mp4")
      const hasVideo = fs.existsSync(demoMp4Path) || fs.existsSync(videoMovPath) || fs.existsSync(videoMp4Path)

      snippets.push({
        id: folder,
        title: meta.title,
        author: meta.author,
        githubUsername: meta['github-username'] || 'unknown',
        description: meta.description,
        tags: meta.tags || [],
        screenshot: `/snippets/${folder}/screenshot.png`,
        code,
        hasVideo,
        videoUrl: hasVideo ? `/snippets/${folder}/demo.mp4` : undefined,
        isNew: isRecent(meta.added),
      })
    }

    // New snippets first; the sort is stable, so folder order holds within each group.
    return snippets.sort((a, b) => Number(!!b.isNew) - Number(!!a.isNew))
  } catch (error) {
    console.error("Error reading snippets:", error)
    return []
  }
}

const NEW_WINDOW_DAYS = 30

/** Whether a meta.yml `added` date (YAML may parse it as a Date) falls within the "New" window. */
function isRecent(added?: string | Date): boolean {
  if (!added) return false
  const time = new Date(added).getTime()
  if (Number.isNaN(time)) return false
  return Date.now() - time < NEW_WINDOW_DAYS * 24 * 60 * 60 * 1000
}
