# Money Tracker — todo

## 1. Scaffold
- [x] git, package.json, tsconfig, .env.example, .gitignore
- [x] SQLite schema + migrations (node:sqlite, no native deps)
- [x] CRUD API: transactions, categories, rules, summary
- [x] Web: Month, Transactions, Add/Edit sheet

## 2. Mail
- [x] IMAP sync of the label with UID cursor + 6-month backfill
- [x] Raw email store, `npm run parse-report`

## 3. Parsing
- [x] Bank parsers: HDFC, ICICI, Axis, SBI, Kotak
- [x] Kind (spend/refund/excluded) + dedupe
- [x] Vitest fixtures per format

## 4. Categorisation
- [x] Merchant normalisation + seed map + learned rules
- [x] Ollama fallback (llama3.2:3b)
- [x] Review screen

## 5. Ship
- [x] PWA manifest + service worker
- [x] Settings page
- [x] install-mac.sh + launchd plist + Tailscale serve

## Waiting on you
- [ ] Gmail app password in `.env`, then `npm run parse-report` against real mail
- [ ] Tune parsers for any formats the report flags (fixtures are reconstructed, not real samples)
- [ ] Deploy on the M1 mini: `scripts/install-mac.sh`

## Review
- 48 tests: one fixture per bank format, plus pipeline (dedupe, edits survive re-read, learned rules), API (refund netting, exclusions, validation), and the Ollama fallback with a stubbed `fetch`.
- Checked in the browser against a seeded demo DB: mobile 375px and desktop, light and dark, add, edit + "always use for merchant", Review.
- Code review fixed:
  - refund wording in a footer flipping a debit
  - one bad MIME message blocking sync forever
  - re-reading without Ollama deleting spends the LLM made
  - unescaped regex from own-account input
  - installer aborting under pipefail
- Mid-month "vs last month" now compares to the same day last month.
- Not verified here:
  - real Gmail IMAP (no credentials on this machine)
  - real Ollama inference (not installed here)
  - launchd + Tailscale (meant for the mini, not this Mac)

## 6. Orders (what each spend bought)
- [x] Fetch the Orders label (per-label cursor, emails.mailbox) + `npm run orders-report`
- [x] Order parsers: Swiggy/Instamart, Zomato/Blinkit, Amazon/Fresh/Now, Zepto, Flipkart + LLM fallback
- [x] Item categories: item rules → keyword map → LLM (cached)
- [x] Match orders ↔ spends; label (meal / Groceries / item) + category; unmatched → Review
- [x] UI: label on rows, "What you bought" in sheet, Review section, link/add
- [ ] Tune against the real orders-report from the mini

## 7. Pastel redesign (reference: money-tracker-ux.mp4)
Plan: `~/.claude/plans/ticklish-finding-turtle.md`
- [x] Foundation: tokens (light + dark), motion helpers, week helpers, stacked-sheet Back fix, extract shared components
- [x] Illustrations + category tiles
- [x] Floating tab bar, desktop rail, toast
- [x] Week chart, sparkline, category pills
- [x] Activity page + pickers
  - Follow-up, not part of this: Activity loads the latest 500 matches, so its count and total stop there; needs a server-side total
- [x] Receipt view + edit form
- [x] Review, Settings, category colours
- [x] Home and Spending pages, wiring, row-to-receipt transition
- [x] Review against plan, browser pass (320 to 1280, light + dark)
- [ ] Try it on the phone: Back gesture, keyboard, swipes, closing pickers with the X

Review: two passes. Fixed late replies reopening a closed receipt, double-tapped Delete losing Undo, a cached copy overwriting a fresh save,
and Undo of a category change, now one server request that also restores the "guess" status. No sideways scroll at 320, 375, 768 or 1280.

## 8. Native iPhone app (`ios/`)

- [x] Simulator runtime, Xcode project, empty app; try the separate Add tab and http://localhost
- [x] Models, API client, app state, theme colours, launch options
- [x] Logic ported with its tests
- [x] Drawings generated from the web components, app icon
- [x] Demo data script
- [x] Connect screen, shared components
- [x] Home, Spending, Activity, Review, Settings, Receipt, Editor
- [x] Tabs, links, offline banner, motion, haptics, accessibility
- [x] UI test, screenshots in light and dark, large text, small iPhone
- [x] Review against the plan, then show it before pushing
- [ ] On the iPhone: signing, Tailscale, haptics, smoothness
