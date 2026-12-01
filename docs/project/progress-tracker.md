# Progress Tracker

Last updated: 23 November 2026
Current phase: Phase 7 finishing, then Phase 8
Current chunk: Chunk 34, shop payment instructions, hand over paid orders and the waiting code badge, plus the docs for Chunks 33 and 34 (pull request open)
Next chunk: Chunk 35, the start of Phase 8: sales per day built from paid and completed orders, expenses (a table, owner and manager only to add), and a daily summary screen for owners and managers. Before starting, ask the owner which expenses the pilot shops track and whether they do a cash up at the end of the day.
After that: customer debts (credit sales), then reports, then owner only cost prices (D047)

## Phases

Phase 0: Product definition, user stories, success metrics: done pending friend interview answers
Phase 1: Tooling, accounts, Git and GitHub, repository, CI, scaffold: done
Phase 2: Multi-tenant database, roles, RLS with isolation tests: done
Phase 3: Authentication, onboarding, shop creation, staff invitations, email confirmation, password reset: done
Phase 4: Design system, catalogue, stock ledger, product screens, dev seed, photos, edit, stock and archive: done
Phase 5: Public storefront, shared browse page, browser cart: done
Phase 6: Orders, delivery, digital receipts, notifications: done. The VAT and eTIMS question to an accountant is still open before real shops use orders.
Phase 7: Seller payment recording and confirmation: done once Chunk 34 is merged (payments 33, payment instructions and hand over 34). A payment gateway or automatic M-Pesa checks are deferred, confirmation stays manual.
Phase 8: Shop ledger, expenses, customer debts, reports, owner only cost prices: next
Phase 9: Anti-theft and staff control module: not started
Phase 10: Subscription billing, platform admin, trust and safety: not started
Phase 11: Hardening: security, performance, accessibility, backups, monitoring: not started
Phase 12: Legal, compliance, pilot launch with 5 shops: not started
Phase 13: Feedback, pricing validation, iteration: not started

## MVP v1 scope

Phases 0 to 8, trimmed Phase 11, Phase 12. Manual subscription handling. Anti-theft (Phase 9) and automated billing (Phase 10) are v1.1. Basic staff invitations and roles are done.

## Working pace

30 to 40 hours per week. Estimate: MVP v1 in 3 to 4 months, full product in 5 to 6 months.

## Budget rule

Zero spend until the pilot is complete (D013, D014). Upgrade Vercel and Supabase before any shop pays real money. Enable GitHub branch protection before the pilot launches, requiring both Checks and Database tests. Known unavoidable spend: a domain (about 12 dollars a year) for shop links and email sending, planned for Phase 12 (D036).

## Pilot shops

5 friends selling women's clothes, shoes and handbags. All five have one staff member each. Payments by cash and M-Pesa (Paybill, Buy Goods Till, Pochi la Biashara). The shop owner checks the M-Pesa message list on their own phone (sometimes a written note or screenshot), sees the money arrived, then hands over the goods. They want the app to check that the amount paid equals the order total (D089). M-Pesa codes are 10 capital letters and digits. Clothes come in sizes and colours together. Each item has one to four photos, and the seller decides how many, with at least one. Photos must be shown whole, never cropped (D059). The friends want a shared page where customers browse products from all five shops, then check out with the shop that owns the product (D053, D058). The shared page lists every shop by default and a shop can opt out (D072). A shop link shows only that shop's products. Each shop chooses pickup only, free delivery or paid delivery with a flat fee (D081).

## Accounts and tools set up

- VS Code, Git, Git Bash, Node 24, npm 11: done and verified
- GitHub account with two-factor: done
- Next.js 16 project with TypeScript strict, Tailwind 4, ESLint, Prettier (Cache Components off, Tailwind loader kept in next.config.ts): done
- Husky, lint-staged, commitlint, Dependabot: done
- GitHub Actions CI with two jobs, Checks and Database tests: done
- Zod, server-only, env validators, Vitest unit tests (run npm run test for the count): done
- sharp as a development only dependency for sample photos in the seed: done
- Docker Desktop, Supabase CLI as a dev dependency: done
- Local database: shops, members, invitations, categories, products, variants, stock ledger, product photos and storage bucket, orders, order items, order lookup attempts and payments, all with RLS: done
- pgTAP tests in supabase/tests/database (551 checks in 18 files after Chunk 33, 582 in 19 files once Chunk 34 is merged), run locally and in CI: done
- Bitwarden, Supabase account and organization, staging project linked, eighteen migrations pushed after Chunk 33 and nineteen once Chunk 34 is pushed (confirm with npx supabase migration list): done
- Auth screens, design system, AppShell, dashboard with a sentence beside every button and a waiting orders message, onboarding, team page, product list, add product, product page, photos, edit, stock and archive screens: done
- Public shop page /s/[slug], product page /s/[slug]/p/[productId], shared page /browse, browser cart /cart, checkout /checkout/[slug], buyer order page /order with M-Pesa code form: done
- Owner screens: shared page /dashboard/visibility/[slug], delivery /dashboard/delivery/[slug], seller orders /dashboard/orders/[slug] with M-Pesa confirm and hand over, About /dashboard/about/[slug], WhatsApp /dashboard/whatsapp/[slug] (all done), payment details /dashboard/payment-info/[slug] (in pull request)
- Public functions get_public_shop, get_public_product, get_public_browse, get_public_checkout_info, place_order, lookup_order, submit_payment; owner functions set_shop_listed, set_shop_delivery, set_shop_about, set_shop_whatsapp, set_shop_payment_instructions (in pull request); team functions cancel_order (owners and managers), release_expired_orders, confirm_payment, reject_payment, mark_order_completed (in pull request) for any active team member: done
- Shared shop access helpers in src/features/shops/access.ts for new code
- Development seed with sample photos: npm run db:seed and npm run db:fresh, local only: done
- Supabase production project: not yet created (second free slot reserved)
- Vercel account and project: not yet created
- Custom SMTP and domain: not yet decided (D036)
- GitHub Pro: not purchased, deferred to pilot stage

## Machine

Windows 11 Pro, 16 GB RAM, Ryzen 7 Pro, SSD with 200 GB free. Virtualization enabled.

## Key facts from the build

Repository URL: https://github.com/Bruno-omondi-Mangoli/sokofashion
Local Studio: http://127.0.0.1:54323 (the cloud dashboard address starts with supabase.com, do not mix them up)
Local fake inbox (confirmation emails): http://127.0.0.1:54324
Local app address: http://localhost:3000 (always use localhost, not 127.0.0.1)
Design guide: http://localhost:3000/design (hidden in production)
Sample public shops locally: /s/mama-njeri, /s/zuri-shoes, /s/amani-bags (Mini Crossbody is a draft on purpose). Shared page: /browse. Cart: /cart. Checkout: /checkout/[slug]. Order page: /order
Local database container: supabase_db_sokofashion (check with docker ps)
Local test accounts after npm run db:fresh: owner1, owner2, owner3 and attendant1 at example.test, password Password123!
Account note: npm run db:reset deletes all local accounts, run npm run db:fresh instead.
Photo bucket: product-images (public read, 500 KB per file, WebP and JPEG only)
Photo table: product_images
Order tables: orders, order_items, order_lookup_attempts and payments. Order reference looks like SF plus six characters from the letters and digits without I, L, O, 0 and 1. M-Pesa code: 10 capital letters and digits.
Order and payment error codes: SF001 not enough stock, SF002 item not available, SF003 shop not available, SF004 shop has too many waiting orders, SF005 phone has too many unpaid orders, SF006 shop does not deliver, SF008 order cannot take a payment, SF009 amount does not match the total, SF011 code already used, SF012 a code is already waiting, SF013 too many codes for this order, SF014 payment already decided, SF015 only a paid order can be handed over, 22023 bad input, 42501 not allowed.
Supabase staging project ref: (your 20 letter ref)
Supabase staging region: (your region)
Supabase production project:
Vercel project:
Domain:
Secrets (database password, service role key) are stored only in Bitwarden. Never in Git or chat.

## Real schema facts (checked on 18 November 2026, updated after Chunk 34)

Tables: categories, countries, order_items, order_lookup_attempts, orders, payments, product_images, product_variants, products, shop_invitations, shop_members, shops, stock_movements, and the view variant_stock (security invoker). RLS is on for every table.
Enums: product_status (draft, active, archived), shop_role (owner, manager, attendant), shop_status (active, suspended), stock_reason (opening, restock, sale, sale_return, adjustment, damage, reversal), order_status (awaiting_payment, paid, completed, cancelled, expired), delivery_method (pickup, delivery), shop_delivery_mode (pickup_only, free_delivery, paid_delivery), payment_status (pending, confirmed, rejected).
Live product means products.status is active. A public shop must also have shops.status active. The shared page also needs shops.is_listed true (default true).
Shops also hold delivery_mode (default pickup_only), delivery_fee_minor, about (up to 500 characters), whatsapp_phone (254 plus nine digits) and payment_instructions (up to 300 characters), all empty when not set.
Orders also hold completed_at and completed_by, set only when the status is completed.
Payments hold order_id, shop_id, mpesa_code, status, amount_minor (only when confirmed), submitted_at, decided_at and decided_by.
New arrivals: a product is new for 14 days after created_at (D086).
Photos: product_images has id, shop_id, product_id, sort_order (1 to 4), storage_path, width, height, byte_size. The path is shop_id/product_id/image_id.ext for the main file and shop_id/product_id/image_id_t.ext for the thumbnail, with ext webp or jpg.
Stock: stock_movements.quantity_change summed per variant. Orders take stock with sale rows and give it back with reversal rows.
Variants: size, colour, shade, volume_ml, expires_on, price_minor (can be empty), is_active.
Anonymous visitors (anon) can read only categories and countries as tables, and can run only get_public_shop, get_public_product, get_public_browse, get_public_checkout_info, place_order, lookup_order and submit_payment. Signed in users can also run set_shop_listed, set_shop_delivery, set_shop_about, set_shop_whatsapp, set_shop_payment_instructions, cancel_order, release_expired_orders, confirm_payment, reject_payment and mark_order_completed, and each refuses by role or membership. Countries is read only for everybody (D068).
All public functions have a fixed search_path.

## Useful commands

npm run check : typecheck, lint, format check, tests and build in one go
npm run db:start, db:stop, db:reset, db:status : local database controls
npm run db:fresh : reset the local database and load sample accounts, shops, products and photos
npm run db:seed : load the sample data without resetting
npm run db:test : database security tests (needs Docker and the local database running)
npx supabase migration list : compare local and staging migrations
npx supabase db push : send merged migrations to staging (dry run first)
Helper for read only schema checks (lasts one terminal window): dbq() { docker exec supabase_db_sokofashion psql -U postgres -d postgres -A -F ' | ' -c "$1"; }
Rule: never merge a pull request unless both CI checks are green.
Rule: after merging, run git switch main, git pull and git log to confirm the work is on main.
Rule: change the database only through new migration files.
Rule: auth settings on staging and production are changed in the dashboard and listed in docs/environments.md.
Rule: create files in Git Bash with touch or mkdir, write content in VS Code.
Rule: every new shop-owned table ships with isolation tests.
Rule: staging holds fake data only.
Rule: access decisions use supabase.auth.getUser on the server, and shop and role come from the database, never from a form.
Rule: important rules are enforced in the database, forms only help.
Rule: colours, fonts and sizes come from design tokens, and every new colour pair is added to the contrast test.
Rule: read a config file before replacing it. next.config.ts must keep the Tailwind loader (D042).
Rule: stock is only ever changed by adding ledger rows through the functions, never by editing.
Rule: database results are checked with Zod before the app uses them (D051).
Rule: the seed script only ever runs locally (D054).
Rule: photo file names are built by the database and the app, never chosen by the browser (D055).
Rule: photos are never cropped, and a test guards it (D059).
Rule: a break it on purpose check must first prove the break took effect (D060).
Rule: a use server file exports only async functions, shared constants and types go in a separate types file.
Rule: parked work stays on its side branch and is never opened as a pull request into main (D066).
Rule: the public reads data only through get_public functions, and seller text is shown as plain text (D064, D071).
Rule: a database test for a function that reads every shop must first switch the seed shops off, inside the test (D073).
Rule: the browser never sends a price, a fee or an amount that decides money, the database decides (D080, D082, D089).
Rule: seller text never reaches a style, colour names go through a fixed lookup (D084).
Rule: test fixtures must use values the real code can produce, for example order references never contain I, L or O.
Rule: a function that must count a failure returns null for it, because a raised error rolls the count back.
Rule: npm run test (unit tests) and npm run db:test (database checks) are different suites with different counts.
Health check: http://localhost:3000/api/health

## Open questions

- Buyers are not told by the app where to pay unless the owner fills in Payment details (D090). Owners must be reminded to do this before the pilot.
- A dishonest attendant can type the right total without receiving money. The confirmer is stored (D089) and the Phase 9 audit trail and alerts will use it.
- Partial and over payments are refused and the seller rejects the code (D089). A way to record a partial payment comes later if the pilot needs it.
- Returns and refunds of completed orders are not built (D091)
- Sellers are told about new orders only by the waiting orders message on the dashboard, the M-Pesa code waiting badge and buyers' WhatsApp messages (D088). Automatic messages come after the pilot.
- Expiry runs when a team member opens the orders list or when someone places an order for that shop. A scheduled job for shops nobody opens is planned for Phase 11.
- Order lookup and code submission lockouts can be triggered on purpose by someone who knows a phone number (D087). Real rate limiting and CAPTCHA come in Phase 11.
- Delivery fees by area, and free delivery above a total: deferred (D081)
- Offers with a was price: deferred, needs a column and database checked prices (D086)
- The New window uses created_at, a real went live date column may replace it (D086)
- About text, WhatsApp number and payment instructions are public seller supplied text. Moderation tools come in Phase 10 and consumer protection wording goes to the Phase 12 lawyer.
- Place order uses plain form fields, move them to shared field components in a cleanup
- Final product name (SokoFashion is the project name, DukaLink is the provisional product name)
- Payment gateway for launch: deferred, confirmation stays manual
- Plan prices after talking to the 5 pilot friends and a few strangers
- Answers to the remaining pilot interview questions (delivery, past losses, what they would pay, how they take photos today)
- Custom SMTP: buy a domain in Phase 12, or create pilot accounts by hand in the dashboard (D036)
- Staging email templates (confirmation and recovery) are locked until custom SMTP exists. Apply supabase/templates files in Phase 12.
- A Swahili speaker must confirm all Swahili text, including category names and the sayings on the public pages (Haba na haba, Pole pole, Kidole kimoja hakivunji chawa), before the pilot (D041)
- Storefront look: Soko Street (D079, D084). Lookbook and 3D stay deferred (D067).
- Lookbook data model (looks, outfits) and stock holding rules: after the pilot (D067)
- Moderation before strangers can sign up: shops are on the shared page by default (D072), so suspension tools (Phase 10) and a takedown process (Phase 12) are needed first
- Photo storage: about 100 to 200 KB per photo with its thumbnail, 100 MB cap per shop, Supabase free storage about 1 GB in total. Recheck the cost table at 100 and 1000 shops.
- Stray photo files if a delete fails: add a cleanup job in Phase 11
- Uploaded files are checked by declared type and size only, add scanning in Phase 11
- Changing which photo is the cover: not built yet
- Adding a new size or colour to an existing product, and switching a variant off: not built yet, add as a small chunk
- Older actions in photos and catalogue still carry their own copy of the shop lookup, move them to src/features/shops/access.ts in a cleanup
- History shows you or a team member, real names come with the audit trail in Phase 9
- Dates are shown in Kenyan time, give each shop its own time zone before other countries launch
- Owner feedback on how the Soko Street look, the add product form, the photo and stock screens feel
- Dark mode: revisit in Phase 11
- Price changes and stock write offs are not alerted on yet, the audit trail and alerts come in Phase 9
- VAT and eTIMS handling of prices and delivery fees: ask an accountant before real shops use orders
- Cosmetics expiry and labelling rules: ask a lawyer or KEBS before the pilot
- Per variant prices exist in the database but the screens use one price per product
- The product list shows the newest 100 products only, add paging if a shop passes that
- Public shop and shared pages page through 48 products at a time with Back and More items links, and the page number is capped at 2000
- CAPTCHA, leaked password protection and stronger rate limits, including for public functions, place_order, lookup_order and submit_payment (Phase 11)
- A change password option for logged in users: add on a settings page later
- Team size limit and the catalogue and photo limits should later come from plan limits in the database
- Phone number login for sellers: needs a paid SMS provider, revisit after the pilot
- Generated TypeScript types for the database: deferred, results are checked with Zod instead (D051), revisit in Phase 11
- Font warning "Failed to find font override values" for Atkinson Hyperlegible Next: harmless, silence with adjustFontFallback false in src/app/layout.tsx if not done yet
- Lawyer questions for Phase 12: foreign Supabase region and Privacy Policy wording, collecting emails, collecting buyer names, phone numbers and delivery addresses, keeping phone numbers in the order lookup attempts table for up to a day, keeping M-Pesa codes and amounts, the shop WhatsApp number and payment instructions being public, ODPC registration, browser storage notice for the cart, trademark and impersonation clause, prohibited and counterfeit goods and image rights clause, takedown process, marketplace duties for disputes and refunds, public price and consumer protection rules for online sellers, controller and processor roles for staff data, data processing agreement with the email provider, font licences, staff activity records and retention

## Notes for the next chat

Chunk 22c removed the parked migration that PR 36 merged by mistake (D066). Chunks 23 to 26 built the public storefront, the shared page with opt out and the browser cart (D068 to D077). The phases were swapped (D078). Chunks 27 to 29 built orders, delivery fees and the seller orders screen (D080 to D083). Chunks 30a and 30b added the Soko Street look, About text and new arrivals (D079, D084 to D086). Chunk 31 added the buyer order lookup (D087) and Chunk 32 seller notifications through a WhatsApp number (D088). Chunk 33 added M-Pesa payment recording with an exact amount check and duplicate code detection (D089), with 63 database checks. Chunk 34 is in a pull request: shops.payment_instructions with an owner screen at /dashboard/payment-info/[slug], payment instructions on the buyer receipt, mark_order_completed with completed_at and completed_by, and the M-Pesa code waiting badge on the orders list (D090, D091), with 31 database checks.

Next is Chunk 35, the start of Phase 8. Plan: a daily sales summary built from paid and completed orders, an expenses table where owners and managers add expenses (attendants cannot), a daily summary screen for owners and managers, with tests for isolation, role limits and totals. Cost prices stay for a later chunk and live in an owner only table (D047). Before starting, ask the owner which expenses the pilot shops track and whether they do a cash up at the end of the day.
