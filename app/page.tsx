import type { Metadata } from "next"
import Link from "next/link"
import { ArrowRight, Github } from "lucide-react"
import { loadSnippets } from "@/lib/snippets-loader"
import { SiteHeader } from "@/components/site/site-header"
import { SiteFooter } from "@/components/site/site-footer"
import { HeroBackground } from "@/components/home/hero-background"
import { NumberTicker } from "@/components/home/number-ticker"
import { DemoMarquee, type MarqueeItem } from "@/components/home/demo-marquee"
import { JsonLd } from "@/components/json-ld"
import { GITHUB_URL, SITE_DESCRIPTION, SITE_NAME, SITE_URL } from "@/lib/site"

export const metadata: Metadata = {
  alternates: { canonical: "/" },
  openGraph: { type: "website", siteName: SITE_NAME, url: "/", title: "SwiftShelf · Free SwiftUI components", description: SITE_DESCRIPTION },
}

export default async function Home() {
  const snippets = await loadSnippets()

  const demos: MarqueeItem[] = snippets
    .filter((s) => s.hasVideo && s.videoUrl)
    .map((s) => ({ id: s.id, title: s.title, videoUrl: s.videoUrl!, screenshot: s.screenshot }))

  // Interleave so neighbouring tiles in each row don't come from the same alphabetical cluster.
  const marquee = [...demos.filter((_, i) => i % 2 === 0), ...demos.filter((_, i) => i % 2 === 1)]

  const linesOfSwift = snippets.reduce((sum, s) => sum + s.code.split("\n").length, 0)

  const stats = [
    { value: snippets.length, label: "components" },
    { value: linesOfSwift, label: "lines of SwiftUI" },
    { value: 0, label: "dependencies", static: true },
  ]

  const steps = [
    {
      n: "01",
      title: "Find it",
      body: `Browse ${snippets.length} components by tag, or search by name. Every one has a recording, so you know how it moves before you read a line.`,
    },
    {
      n: "02",
      title: "Copy one file",
      body: "Each component lives in a single snippet.swift. Paste it into your project and it builds. Apple frameworks only.",
    },
    {
      n: "03",
      title: "Make it yours",
      body: "Plain SwiftUI split into MARK sections. Swap colors, retune the springs, change the haptics. Nothing is hidden behind a package.",
    },
  ]

  const structuredData = {
    "@context": "https://schema.org",
    "@graph": [
      {
        "@type": "WebSite",
        name: SITE_NAME,
        url: SITE_URL,
        description: SITE_DESCRIPTION,
        sameAs: [GITHUB_URL],
      },
      {
        "@type": "CollectionPage",
        name: "Free SwiftUI components",
        url: SITE_URL,
        isAccessibleForFree: true,
        mainEntity: {
          "@type": "ItemList",
          numberOfItems: snippets.length,
          itemListElement: snippets.map((s, i) => ({
            "@type": "ListItem",
            position: i + 1,
            name: s.title,
            url: `${SITE_URL}/snippet/${s.id}`,
          })),
        },
      },
    ],
  }

  return (
    <>
      <JsonLd data={structuredData} />
      <SiteHeader />
      <main className="relative overflow-hidden">
        <section className="relative isolate pb-16 md:pb-24">
          <HeroBackground />

          <div className="container mx-auto flex flex-col items-center px-4 pt-14 text-center md:pt-24">
            <p className="animate-fade-in-up mb-5 inline-flex items-center gap-2 font-mono text-xs text-muted-foreground">
              <span className="h-1.5 w-1.5 rounded-full bg-swift" />
              Open-source SwiftUI library
            </p>

            <h1 className="animate-fade-in-up animation-delay-200 max-w-4xl text-balance text-[2.4rem] font-semibold leading-[1.05] tracking-[-0.035em] sm:text-6xl lg:text-7xl">
              Ship beautiful iOS apps, <span className="text-muted-foreground">one file at a time.</span>
            </h1>

            <p className="animate-fade-in-up animation-delay-400 mt-5 max-w-xl text-pretty text-[15px] leading-relaxed text-muted-foreground sm:mt-6 sm:text-lg">
              {snippets.length} SwiftUI components to paste straight into your project. No packages, no setup. Every demo below is the real code running.
            </p>

            <div className="animate-fade-in-up animation-delay-600 mt-7 flex w-full max-w-sm items-center justify-center gap-2.5 sm:w-auto sm:max-w-none sm:gap-3">
              <Link
                href="/library"
                className="inline-flex h-11 flex-1 items-center justify-center gap-2 whitespace-nowrap rounded-full bg-foreground px-4 text-sm font-medium text-background transition-transform hover:scale-[1.03] active:scale-[0.98] sm:flex-none sm:px-6"
              >
                Browse all {snippets.length} <ArrowRight className="h-4 w-4" />
              </Link>
              <a
                href="https://github.com/luizmellodev/swiftshelf"
                target="_blank"
                rel="noopener noreferrer"
                className="inline-flex h-11 flex-1 items-center justify-center gap-2 whitespace-nowrap rounded-full border border-white/15 px-4 text-sm font-medium transition-colors hover:border-white/30 hover:bg-white/[0.04] sm:flex-none sm:px-6"
              >
                <Github className="h-4 w-4" /> Star on GitHub
              </a>
            </div>

            <dl className="animate-fade-in-up animation-delay-600 mt-8 flex flex-wrap items-baseline justify-center gap-x-5 gap-y-2 font-mono text-[11px] text-muted-foreground sm:gap-10">
              {stats.map((stat, i) => (
                <div key={stat.label} className="flex items-baseline gap-1.5">
                  <dd className="font-sans text-base font-semibold tracking-tight text-foreground sm:text-lg">
                    {stat.static ? stat.value : <NumberTicker value={stat.value} delay={900 + i * 150} />}
                  </dd>
                  <dt className="order-last whitespace-nowrap">{stat.label}</dt>
                </div>
              ))}
            </dl>
          </div>

          {marquee.length > 0 && (
            <div aria-label="Live component demos" className="animate-fade-in-up animation-delay-1000 mt-12 md:mt-16">
              <DemoMarquee items={marquee} />
            </div>
          )}
        </section>

        <section className="border-t border-white/[0.06] py-16 md:py-24">
          <div className="container mx-auto px-4">
            <h2 className="max-w-xl text-3xl font-semibold tracking-tight md:text-4xl">
              From browser to build in a minute.
            </h2>
            <ol className="mt-10 grid gap-10 md:grid-cols-3 md:gap-8">
              {steps.map((step) => (
                <li key={step.n} className="border-t border-white/10 pt-5">
                  <span className="font-mono text-xs text-swift">{step.n}</span>
                  <h3 className="mt-2 text-lg font-semibold">{step.title}</h3>
                  <p className="mt-2 text-sm leading-relaxed text-muted-foreground">{step.body}</p>
                </li>
              ))}
            </ol>
          </div>
        </section>

        <section className="container mx-auto px-4 pb-20 md:pb-28">
          <div className="flex flex-col items-start gap-6 rounded-3xl border border-white/[0.08] bg-card px-6 py-10 sm:px-10 md:flex-row md:items-center md:justify-between">
            <div>
              <h2 className="text-2xl font-semibold tracking-tight md:text-3xl">Built something worth sharing?</h2>
              <p className="mt-2 max-w-lg text-muted-foreground">
                Open a pull request with your snippet, a screenshot and a short recording. CI checks the rest.
              </p>
            </div>
            <Link
              href="/contribute"
              className="inline-flex h-11 shrink-0 items-center gap-2 rounded-full bg-swift px-6 text-sm font-medium text-swift-foreground transition-transform hover:scale-[1.03] active:scale-[0.98]"
            >
              How to contribute <ArrowRight className="h-4 w-4" />
            </Link>
          </div>
        </section>
      </main>
      <SiteFooter />
    </>
  )
}
