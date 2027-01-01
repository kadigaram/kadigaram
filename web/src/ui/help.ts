// The app's Help screen content (KadigaramCore/Resources/*.lproj/Help.md), shown with the same
// simple Markdown rules as HelpView: # and ## headings, "- " bullets and **bold**.

import enHelp from '../../../kadigaram/ios/KadigaramCore/Sources/KadigaramCore/Resources/en.lproj/Help.md?raw'
import taHelp from '../../../kadigaram/ios/KadigaramCore/Sources/KadigaramCore/Resources/ta.lproj/Help.md?raw'
import type { Lang } from '../i18n'

const HELP: Partial<Record<Lang, string>> = { en: enHelp, ta: taHelp }

function inline(text: string): string {
  const escaped = text.replace(/[&<>"']/g, (ch) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[ch] as string)
  return escaped.replace(/\*\*(.+?)\*\*/g, '<strong>$1</strong>')
}

/** Help as HTML. Sanskrit has no help file in the app, which falls back to English. */
export function helpHtml(lang: Lang): string {
  const out: string[] = []
  let inList = false
  for (const raw of (HELP[lang] ?? enHelp).split('\n')) {
    const line = raw.trim()
    const isItem = line.startsWith('- ')
    if (inList && !isItem) {
      out.push('</ul>')
      inList = false
    }
    if (!line) continue
    if (line.startsWith('## ')) out.push(`<h3>${inline(line.slice(3))}</h3>`)
    else if (line.startsWith('# ')) out.push(`<h2>${inline(line.slice(2))}</h2>`)
    else if (isItem) {
      if (!inList) out.push('<ul>')
      inList = true
      out.push(`<li>${inline(line.slice(2))}</li>`)
    } else out.push(`<p>${inline(line)}</p>`)
  }
  if (inList) out.push('</ul>')
  return out.join('\n')
}
