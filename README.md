# SokoFashion

A multi-tenant platform that gives small fashion shops in Kenya a public online storefront, M-Pesa and cash payment recording, and a shop ledger that makes staff theft visible. Built solo as a capstone project, aimed at five real pilot shops.

Live app: https://sokofashion.vercel.app/

Demo accounts are given in the submitted Google Doc, not in this public file. The live app holds clearly labelled demo data only. Never send real money through it.

## The problem

The pilot owners sell women's clothes, shoes and handbags on WhatsApp and in small shops. Today they:

- confirm M-Pesa payments by reading messages on their own phone, then hand over goods,
- keep stock in their heads or in notebooks,
- have one staff member each and no way to tell when a sale is not recorded, a cheap item is sold while an expensive one leaves, or cash goes missing.

## UN Sustainable Development Goals

- SDG 8, Decent work and economic growth: tools that help small businesses keep honest books and grow.
- SDG 5, Gender equality: the pilot shops are women-owned, and cheap, simple tools support their economic independence.
- SDG 9, Industry, innovation and infrastructure: a low-data web app designed for cheap phones and weak connections.

## Features

Buyers (no account needed):

- Public shop page for each shop, and a shared browse page listing every participating shop.
- Product pages with one to four photos, always shown whole and never cropped, with size, colour and shade pickers.
- Browser cart, one cart per shop, and checkout with pickup, free delivery or a flat delivery fee.
- Order lookup by order reference plus phone number, a receipt, and an M-Pesa code form.
- WhatsApp button that opens a chat with the shop about the order.

Sellers and staff (sign in with email and password):

- Shop creation, roles (owner, manager, attendant) and staff invitations.
- Catalogue: categories, products, variants (size times colour), up to four compressed photos, draft, live and archived states.
- Stock as an append-only ledger. Mistakes are corrected with reversal rows, never edits.
- Orders: confirm an M-Pesa code by typing the exact amount, mark paid in cash, hand over goods, cancel, and automatic expiry after 24 hours.
- Quick sales for walk-in customers that reduce the stock of the exact item sold.
- Expenses (stock purchases, transport, rent, airtime, staff pay) and a daily summary.
- Owner-only cash up with a carried-over float, a day lock, and undo of the latest cash up.

## Advanced feature: anti-theft reconciliation

Three records are compared so that gaps show up on their own:

1. Stock only moves through ledger rows written by database functions. A sale reduces the stock of the exact variant sold.
2. Every sale stores the list price and the amount received, so a hidden discount is a visible gap.
3. At closing time the attendant types the cash in the till and the items counted, without seeing the expected figures. The owner then sees the expected cash and stock frozen by the database, the variance, and the owner does the cash up.

Who confirmed a payment, who took cash and who counted is stored on every record, ready for a full audit trail later.

## Tech stack and why

| Part                    | Choice                                            | Why                                                                                                                   |
| ----------------------- | ------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------- |
| App                     | Next.js 16 (App Router), React, TypeScript strict | One language end to end. Server rendering sends less to cheap phones.                                                 |
| Styling                 | Tailwind CSS 4 with design tokens                 | Colours, fonts and sizes live in one file, and an automated test checks text contrast.                                |
| Database, auth, storage | Supabase (Postgres, Auth, Storage)                | Postgres can enforce money and tenant rules itself, so no screen can bypass them. Free tier fits the zero spend rule. |
| Validation              | Zod                                               | Every result from the database is checked at runtime before the app uses it.                                          |
| Tests                   | Vitest and pgTAP                                  | Fast unit tests for logic, and database tests that try to break the rules.                                            |
| CI                      | GitHub Actions                                    | Two jobs, Checks and Database tests, run on every pull request.                                                       |
| Hosting                 | Vercel (Hobby plan) and Supabase (free plan)      | Zero cost until the pilot ends.                                                                                       |
| Email                   | Brevo SMTP                                        | The built-in Supabase sender only reaches team members, so a custom sender was needed for real sign-ups.              |

## Security

- Row Level Security is on for every table, and tests try to read and write another shop's data.
- Money, prices, delivery fees and stock are decided by the database. The browser never sends a price.
- Staff roles are a fixed enum and cannot be changed through the public API.
- Public pages read only through database functions that return safe columns and live products only.
- Seller text is shown as plain text only, and a test bans raw HTML injection on public pages.
- Order lookup and code submission have per phone lockouts after repeated wrong guesses.

## Testing

- 345 Vitest unit tests in 50 files (`npm run test`).
- 851 pgTAP database checks in 22 files (`npm run db:test`, needs Docker).
- `npm run check` runs typecheck, lint, format check, tests and the production build.
- GitHub Actions runs both suites on every pull request, and 61 pull requests have been merged.

## Run it locally

1. Install Node.js 24 LTS, Git and Docker Desktop.
2. Clone the repository and run `npm install`. This also installs the Git hooks.
3. Copy `.env.example` to `.env.local` and fill in the values.
4. Run `npm run db:start`, then `npm run db:fresh` to load sample accounts, shops, products and photos (local only).
5. Run `npm run dev` and open http://localhost:3000. Always use localhost, not 127.0.0.1.
6. Sample shops: /s/mama-njeri, /s/zuri-shoes, /s/amani-bags. Shared page: /browse.

Useful commands: `npm run check`, `npm run db:test`, `npm run db:fresh`.

## Screenshots

![Shared browse page](docs/screenshots/01-browse.png)
![Shop page](docs/screenshots/02-shop.png)
![Product page](docs/screenshots/03-product.png)
![Checkout](docs/screenshots/04-checkout.png)
![Seller dashboard](docs/screenshots/05-dashboard.png)
![Orders and M-Pesa confirmation](docs/screenshots/06-orders.png)
![Quick sale](docs/screenshots/07-quick-sale.png)
![Closing count](docs/screenshots/08-closing-count.png)
![Cash up with difference](docs/screenshots/09-cash-up.png)
![Test results](docs/screenshots/10-tests.png)

## Honest status

- No pilot has run yet. The live app contains demo data, and no real money has moved through it.
- Payment confirmation is manual by design. There is no M-Pesa gateway yet.
- Not built yet: returns and refunds, customer debts, reports, owner-only cost prices, automatic messages, audit alerts and subscription billing.
- Needed before real shops pay: paid hosting plans, a domain, an accountant opinion on VAT and eTIMS, a lawyer review of data protection and marketplace duties, and a Swahili speaker to check all Swahili text.

## Project records

The reasons behind every major design choice are kept as numbered decisions (D001 to D102) in the project decisions log.
