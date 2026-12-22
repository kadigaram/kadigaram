import { defineConfig } from 'vitest/config'
import { readFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

const repoRoot = fileURLToPath(new URL('..', import.meta.url))
const pkg = JSON.parse(readFileSync(new URL('./package.json', import.meta.url), 'utf8')) as { version: string }
// In GitHub Actions the commit is added, so a report says exactly which build the tester saw.
const commit = process.env.GITHUB_SHA ? `+${process.env.GITHUB_SHA.slice(0, 7)}` : ''

export default defineConfig({
  // Relative paths, so the site works at https://<owner>.github.io/<repo>/ and from any folder.
  base: './',
  define: {
    __APP_VERSION__: JSON.stringify(`${pkg.version}${commit}`),
  },
  server: {
    // The page reads the app's translations from kadigaram/ios, outside web/.
    fs: { allow: [repoRoot] },
  },
  test: {
    include: ['test/**/*.test.ts'],
  },
})
