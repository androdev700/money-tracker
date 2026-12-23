# Money Tracker

A personal tracker for spending only. It reads bank alert emails from a Gmail label, pulls out each spend, and categorises it. You see the month broken down by category and can edit, add or delete anything. It runs on a Mac mini and you reach it from anywhere over Tailscale.

## How it works

```
Gmail label ──IMAP──▶ emails table ──▶ bank regex parser ──(no match)──▶ Ollama (llama3.2:3b)
                                              │
                                              ▼
                   spend / refund / not-spend ▶ dedupe ▶ merchant → category ▶ transactions
                                                                 ▲
                                          rules learned from your edits
```

- **Sync:** runs every 15 minutes and from **Settings → Sync now**. The first run backfills `BACKFILL_MONTHS` (6 by default).
- **Parsers:** each bank has its own (HDFC, ICICI, Axis, SBI, Kotak) in `server/parsers/`. Alerts in an unknown format go to the local LLM. If that's off or fails, the email lands in **Review**.
- **Not counted:**
  - credit card bill payments (CRED, BillDesk, "payment received")
  - transfers to accounts listed under **Settings → Your own accounts**
  - wallet top-ups
  - incoming money

  These rows are still visible under **All → Not counted**.
- **Refunds:** subtracted from the category of the original purchase.
- **Duplicates:** two alerts with the same UPI reference count once. So do two alerts with the same amount on the same card within 15 minutes. You can override with *Not a duplicate*.
- **Categories:** your merchant rules apply first, then a built-in keyword map, then the LLM. Anything guessed or unknown waits in **Review**. Picking a category there saves a rule, so that merchant is never asked about again.
- **Your changes are final:** edits and deletes are never overwritten by a sync or a re-read.

## Orders: what each spend bought

Set `GMAIL_ORDERS_LABEL` (e.g. `Orders`) and the app also reads order confirmations from that label:
- **Read directly:** Swiggy, Instamart, Zomato, Amazon, Flipkart, Decathlon and BookMyShow.
- **Other senders:** handled by the local model, but only when an email looks like a purchase with an amount.

Each order is matched to the spend that paid for it: the same amount (±₹1), close in time, preferring a spend named like the shop. The spend then gets a label and a category:
- **Food:** one dish names the spend; several dishes make it a meal (Breakfast, Lunch, Snacks, Dinner, Late-night).
- **Groceries:** a basket of several grocery items is labelled "Groceries".
- **Everything else:** each item gets a category (a mop goes to Home, a coolant to Vehicle), and the spend takes the category of its largest item.

Open a spend to see **What you bought**. Re-filing an item there is remembered for that product.

Orders never create or change amounts. An order with no matching payment waits in **Review**, where you can add it as a spend, link it to one, or ignore it.

`npm run orders-report` is a dry run. It shows every order read, the spend it matched and the label it would get, plus the order emails nothing could read.

## Setup on the Mac mini

1. **Gmail label.** Make sure your bank alerts land in the `transactions` label. If they don't, create a Gmail filter for the bank senders that applies the label, ticking "also apply to matching conversations":
   `from:(hdfcbank.net OR hdfcbank.bank.in OR icicibank.com OR axisbank.com OR sbi.co.in OR sbicard.com OR kotak.com)`
2. **App password.** This needs 2-Step Verification on your Google account. Create one at https://myaccount.google.com/apppasswords.
3. **Tailscale.** Install it on the mini and on your phone (https://tailscale.com/download) and sign in to both. In the admin console under **DNS**, enable **MagicDNS** and **HTTPS Certificates**. The PWA needs HTTPS.
4. **Install:**
   ```bash
   git clone <this repo> ~/money-tracker && cd ~/money-tracker
   scripts/install-mac.sh          # first run creates .env
   ```
5. Put `GMAIL_USER` and `GMAIL_APP_PASSWORD` into `.env`, then run `scripts/install-mac.sh` again. The script:
   - installs Node and Ollama
   - pulls the model in `OLLAMA_MODEL` (default `llama3.2:3b`, about 2 GB, fine on 8 GB RAM)
   - builds the app
   - registers a launchd agent that restarts on crash and at login
   - runs `tailscale serve`
6. **Check the parsers against your real mail:**
   ```bash
   npm run parse-report
   ```
   This shows parse coverage per sender, the emails it couldn't read, and merchants it couldn't categorise. It's a dry run, so no transactions are written.
7. **On your phone,** open `https://<mini-name>.<tailnet>.ts.net`, then use Share → **Add to Home Screen** (iOS) or Install (Android).

**Mac mini settings:**
- In System Settings → Energy, turn on *Prevent automatic sleeping* and *Start up automatically after a power failure*.
- Turn on automatic login (Users & Groups). The service is a user LaunchAgent, so it starts when you log in.

## Put the app on an iPhone

`ios/` is a native app with the same features as the web app. You need an iPhone on iOS 27, a cable for the first time, a free Apple account, and a Mac with this repo and Xcode 27 or later (from the App Store).

1. **Sign in to Xcode.** In Xcode → Settings → **Apple Accounts**, add your Apple account and select it. Then click **Manage Certificates** and **+**, and choose **Apple Development**.
2. **Find your team id.** A free account has one too: Xcode calls it your Personal Team. Run this and copy the 10 characters after `OU=`:
   ```bash
   security find-certificate -c "Apple Development" -p | openssl x509 -noout -subject
   ```
3. **Fill in your settings:**
   ```bash
   cp ios/Config/Local.xcconfig.example ios/Config/Local.xcconfig   # git ignores the copy
   open -e ios/Config/Local.xcconfig
   ```
   - `DEVELOPMENT_TEAM`: your team id.
   - `BUNDLE_ID`: a name nobody else uses, like `com.yourname.MoneyTracker`.

   Don't choose a team in Xcode's **Signing & Capabilities** screen. That writes it into the project file, which git tracks.
4. **Connect the iPhone.** Plug it in and tap **Trust**. Open `ios/MoneyTracker.xcodeproj` and choose your iPhone in the menu at the top of the window. If it isn't there, choose **Manage Devices…** and pair it. If Xcode offers to **Get** iOS, let it.
5. **Turn on Developer Mode** on the iPhone, under Settings → Privacy & Security. It only appears after the iPhone has been connected to Xcode. The iPhone restarts and asks you to confirm.
6. **Run it** with the ▶ button. If the iPhone won't open the app, go to Settings → General → **VPN & Device Management**, tap your developer certificate and trust it. Then press ▶ again.
7. **Connect to your server.** With Tailscale connected on the iPhone, type the mini's name: `<mini-name>.<tailnet>.ts.net`. The app remembers it.

With a free account the app stops opening after 7 days. Run it from Xcode again to get 7 more. Nothing is lost, because your data is on the mini.

## Day to day

| Task | How |
|---|---|
| Update after `git pull` | `scripts/install-mac.sh` (idempotent) |
| Restart | `launchctl kickstart -k gui/$(id -u)/com.money-tracker` |
| Logs | `tail -f ~/Library/Logs/money-tracker/server.log` |
| Back up | `sqlite3 data/money.db ".backup ~/money-backup.db"` (or let Time Machine cover `data/`) |
| Start over from a date | set `SYNC_FROM=2026-10-01` in `.env`, then `npm run reset-data` (preview) and `npm run reset-data -- --yes` (backs up to `data/backups/`, keeps learned rules), then restart |
| Regex only, no LLM | set `OLLAMA_URL=` in `.env` and restart |

## Development

```bash
npm install
npm run dev:server   # API on :4100 (reads .env)
npm run dev:web      # Vite on :5173, proxies /api
npm test             # parsers, pipeline, API, LLM fallback
npm run typecheck
scripts/test-ios.sh  # iPhone app: unit and UI tests on a simulator, with demo data (needs Xcode)
```

**When a bank email doesn't parse:**
1. Add an anonymised copy to `tests/fixtures/alerts.ts`.
2. Adjust that bank's patterns in `server/parsers/<bank>.ts`.
3. Run **Settings → Re-read all emails**.
