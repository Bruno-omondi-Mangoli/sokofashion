# Progress Tracker

Last updated: 3 December 2026
Current phase: Phase 8
Current chunk: Chunk 37, closing counts of cash and stock for the owner (D100, D101), pull request open
Next chunk: Chunk 38, customer debts (credit sales). Before starting, ask the owner how the pilot shops record debts today.
After that: reports, then owner only cost prices (D047

## Phases

Phase 0: Product definition, user stories, success metrics: done pending friend interview answers
Phase 1: Tooling, accounts, Git and GitHub, repository, CI, scaffold: done
Phase 2: Multi-tenant database, roles, RLS with isolation tests: done
Phase 3: Authentication, onboarding, shop creation, staff invitations, email confirmation, password reset: done
Phase 4: Design system, catalogue, stock ledger, product screens, dev seed, photos, edit, stock and archive: done
Phase 5: Public storefront, shared browse page, browser cart: done
Phase 6: Orders, delivery, digital receipts, notifications: done. The VAT and eTIMS question to an accountant is still open before real shops use orders.
Phase 7: Seller payment recording and confirmation: done (payments 33, payment instructions and hand over 34). A payment gateway or automatic M-Pesa checks are deferred, confirmation stays manual.
Phase 8: Shop ledger, expenses, customer debts, reports, owner only cost prices: in progress. Chunk 35 (cash payments, expenses, daily summary) merged. Chunk 36 (quick sales with stock, cash up, day lock) in review. Next: Chunk 37 stock count, then debts, reports, cost prices.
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

5 friends selling women's clothes, shoes and handbags. All five have one staff member each. Payments by cash and M-Pesa (Paybill, Buy Goods Till, Pochi la Biashara). The shop owner checks the M-Pesa message list on their own phone (sometimes a written note or screenshot), sees the money arrived, then hands over the goods. They want the app to check that the amount paid equals the order total (D089). M-Pesa codes are 10 capital letters and digits. Clothes come in sizes and colours together. Each item has one to four photos, and the seller decides how many, with at least one. Photos must be shown whole, never cropped (D059). The friends want a shared page where customers browse products from all five shops, then check out with the shop that owns the product (D053, D058). The shared page lists every shop by default and a shop can opt out (D072). A shop link shows only that shop's products. Each shop chooses pickup only, free delivery or a delivery fee (D081). Expenses they track: stock purchases, transport, rent, airtime and staff pay (D093). The owners do a cash up at the end of the day and want to count and confirm it themselves (D095). Shops also take cash for walk in sales that never go through the shop link (D094). The owner wants stock to balance so that staff theft shows up: every walk in sale reduces the stock of the exact item sold, and stock is counted weekly or monthly before restocking, with new stock entered into the system when it arrives (D094, D098).

## Accounts and tools set up

- VS Code, Git, Git Bash, Node 24, npm 11: done and verified
- GitHub account with two-factor: done
- Next.js 16 project with TypeScript strict, Tailwind 4, ESLint, Prettier (Cache Components off, Tailwind loader kept in next.config.ts): done
- Husky, lint-staged, commitlint, Dependabot: done
- GitHub Actions CI with two jobs, Checks and Database tests: done
- Zod, server-only, env validators, Vitest unit tests (run npm run test for the count): done
- sharp as a development only dependency for sample photos in the seed: done
- Docker Desktop, Supabase CLI as a dev dependency: done
- Local database: shops, members, invitations, categories, products, variants, stock ledger, product photos and storage bucket, orders, order items, order lookup attempts, payments, expenses, quick sales, quick sale items and cash ups, all with RLS: done
- pgTAP tests in supabase/tests/database: 671 checks in 20 files after Chunk 35, plus 122 in quick_sales_cash_up.test.sql once Chunk 36 is merged (793 in 21 files, confirm with npm run db:test), run locally and in CI: done
- Bitwarden, Supabase account and organization, staging project linked, twenty migrations pushed after Chunk 35 and twenty-one once Chunk 36 is pushed (confirm with npx supabase migration list): done
- Auth screens, design system, AppShell, dashboard with a sentence beside every button and a waiting orders message, onboarding, team page, product list, add product, product page, photos, edit, stock and archive screens: done
- Public shop page /s/[slug], product page /s/[slug]/p/[productId], shared page /browse, browser cart /cart, checkout /checkout/[slug], buyer order page /order with M-Pesa code form: done
- Owner and team screens: shared page /dashboard/visibility/[slug], delivery /dashboard/delivery/[slug], seller orders /dashboard/orders/[slug] with M-Pesa confirm, cash payment and hand over, About /dashboard/about/[slug], WhatsApp /dashboard/whatsapp/[slug], payment details /dashboard/payment-info/[slug], money /dashboard/money/[slug] (owners and managers), quick sale /dashboard/quick-sale/[slug] (every team member), cash up /dashboard/cash-up/[slug] (owner only): done, the quick sale and cash up screens are in the Chunk 36 pull request
- Public functions get_public_shop, get_public_product, get_public_browse, get_public_checkout_info, place_order, lookup_order, submit_payment: done
- Owner functions set_shop_listed, set_shop_delivery, set_shop_about, set_shop_whatsapp, set_shop_payment_instructions, get_cash_up_preview, confirm_cash_up, void_cash_up, void_quick_sale, void_expense: done
- Manager and owner functions cancel_order, add_expense, get_daily_summary: done
- Any active team member: release_expired_orders, confirm_payment, reject_payment, mark_order_paid_cash, mark_order_completed, add_quick_sale, list_sellable_variants: done
- Internal helpers nobody outside can run: cash_locked_through, cash_up_figures, release_order_stock, expire_stale_orders_for_shop
- Shared shop access helpers in src/features/shops/access.ts for new code
- Money feature folder src/features/money (actions, queries, schemas, errors, dates, format, categories, lines)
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
Order and payment error codes: SF001 not enough stock, SF002 item not available, SF003 shop not available, SF004 shop has too many waiting orders, SF005 phone has too many unpaid orders, SF006 shop does not deliver, SF008 order cannot take a payment, SF009 amount does not match the total, SF011 code already used, SF012 a code is already waiting, SF013 too many codes for this order, SF014 payment already decided, SF015 only a paid order can be handed over, SF016 too many expenses, SF017 already cancelled (expense, quick sale or cash up), SF018 too many quick sales, SF019 cash for that day is already counted, SF020 that day is already counted by a cash up, 22023 bad input, 42501 not allowed.
Supabase staging project ref: (your 20 letter ref)
Supabase staging region: (your region)
Supabase production project:
Vercel project:
Domain:
Secrets (database password, service role key) are stored only in Bitwarden. Never in Git or chat.

## Real schema facts (updated after Chunk 36)

Tables: categories, countries, order_items, order_lookup_attempts, orders, payments, product_images, product_variants, products, shop_invitations, shop_members, shops, stock_movements, expenses, quick_sales, quick_sale_items, cash_ups, and the view variant_stock (security invoker). RLS is on for every table.
Enums: product_status (draft, active, archived), shop_role (owner, manager, attendant), shop_status (active, suspended), stock_reason (opening, restock, sale, sale_return, adjustment, damage, reversal), order_status (awaiting_payment, paid, completed, cancelled, expired), delivery_method (pickup, delivery), shop_delivery_mode (pickup_only, free_delivery, paid_delivery), payment_status (pending, confirmed, rejected), payment_method (mpesa, cash), expense_category (stock_purchase, transport, rent, airtime, staff_pay, other), expense_source (cash, mpesa).
Live product means products.status is active. A public shop must also have shops.status active. The shared page also needs shops.is_listed true (default true).
Shops also hold delivery_mode, delivery_fee_minor, about, whatsapp_phone and payment_instructions, all empty when not set.
Orders also hold completed_at, completed_by, paid_method, paid_at and paid_by.
Payments hold order_id, shop_id, mpesa_code, status, amount_minor (only when confirmed), submitted_at, decided_at and decided_by.
Expenses hold shop_id, category, amount_minor, spent_on, paid_from, note, created_by, voided_at, voided_by, void_reason. Row security hides staff_pay from managers and everything from attendants.
Quick sales hold shop_id, sale_date (Kenyan day), method, list_total_minor, received_minor (never above the list total), note (at least 3 characters when received is lower), created_by, voided_at, voided_by, void_reason. Quick sale items hold the product, variant, name, label, quantity, unit price and stock_movement_id. Owners and managers read all quick sales, other team members read their own.
Cash ups hold shop_id, from_date, up_to_date, opening_float_minor, the three cash parts, expected_minor, counted_minor, difference_minor, taken_out_minor, next_float_minor, note, created_by and the void fields. One active cash up per shop and day. Only the owner reads them. Nobody writes the three new tables directly.
Lock order: every cash writer takes the cashbook lock first, then expenses or orders. stock_movements_before_insert takes a per variant stock lock.
New arrivals: a product is new for 14 days after created_at (D086).
Photos: product_images has id, shop_id, product_id, sort_order (1 to 4), storage_path, width, height, byte_size. The path is shop_id/product_id/image_id.ext for the main file and shop_id/product_id/image_id_t.ext for the thumbnail, with ext webp or jpg.
Stock: stock_movements.quantity_change summed per variant. Orders and quick sales take stock with sale rows and give it back with reversal rows. A sale row cannot take stock below zero (trigger, code 23514).
Variants: size, colour, shade, volume_ml, expires_on, price_minor (can be empty), is_active.
Anonymous visitors (anon) can read only categories and countries as tables, and can run only get_public_shop, get_public_product, get_public_browse, get_public_checkout_info, place_order, lookup_order and submit_payment. Signed in users can also run the owner, manager and team functions listed above, and each refuses by role or membership. Countries is read only for everybody (D068).
All public functions have a fixed search_path.
Closing counts hold shop_id, count_date, counted_cash_minor, expected_cash_minor, cash_difference_minor, float_known, note and created_by. Closing count items hold product, counted_qty (empty when not counted), expected_qty and the unit price. Only the owner reads them. Error SF021 means too many counts today.

## Useful commands

npm run check : typecheck, lint, format check, tests and build in one go
npm run db:start, db:stop, db:reset, db:status : local database controls
npm run db:fresh : reset the local database and load sample accounts, shops, products and photos
npm run db:seed : load the sample data without resetting
npm run db:test : database security tests (needs Docker and the local database running)
npx supabase migration list : compare local and staging migrations
npx supabase db push : send merged migrations to staging (dry run first with --dry-run)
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
Rule: a break it on purpose check must first prove the break took effect (D060): edit, rebuild, grep the function definition, run the tests, expect the named failures, restore.
Rule: a use server file exports only async functions, shared constants and types go in a separate types file.
Rule: parked work stays on its side branch and is never opened as a pull request into main (D066).
Rule: the public reads data only through get_public functions, and seller text is shown as plain text (D064, D071).
Rule: a database test for a function that reads every shop must first switch the seed shops off, inside the test (D073).
Rule: the browser never sends a price, a fee or an amount that decides money, the database decides (D080, D082, D089, D094, D095).
Rule: seller text never reaches a style, colour names go through a fixed lookup (D084).
Rule: test fixtures must use values the real code can produce, for example order references never contain I, L or O, and a column with a foreign key to auth.users needs a real auth.users row in the test.
Rule: a test that searches a whole JSON answer for a word can match a harmless key, search for the exact key and value.
Rule: a function that must count a failure returns null for it, because a raised error rolls the count back.
Rule: every cash writer takes the cashbook lock first, then its own locks (D096).
Rule: npm run test (unit tests) and npm run db:test (database checks) are different suites with different counts.
Health check: http://localhost:3000/api/health

## Open questions

- COwners count the cash at closing time, because a cash up locks cash for every day up to its day (D096, D099). Undo exists (D097). Watch whether it causes trouble in the pilot.
- A late M-Pesa confirmation after a cash up counts on the day it is confirmed. confirm_payment has no test for the late case yet.
- Quick sales are today only, there is no way to record a forgotten walk in sale for an earlier day.
- Quick sales use one list price per variant. A seller who lowers the price must type a note, and the owner reads the gap. Fixed discounts or price overrides by role are not built.
- A sale that is never recorded is caught only by the cash up and the stock count. Chunk 37 builds the count (D098). The pilot shops should count fast moving items weekly.
- The stock count is not blind yet because it is not built. Managers can currently add stock and count corrections (D061), the request and approval workflow is Phase 9.
- VAT and eTIMS handling of prices, delivery fees and walk in sale receipts: ask an accountant before real shops use orders or quick sales.
- Staff activity records (who sold, who took cash, who counted) are personal data about staff: add to the Phase 12 lawyer list.
- Buyers are not told by the app where to pay unless the owner fills in Payment details (D090). Owners must be reminded to do this before the pilot.
- A dishonest attendant can type the right total without receiving money. The confirmer is stored (D089, D092) and the Phase 9 audit trail and alerts will use it.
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
- Owner feedback on how the Soko Street look, the add product form, the photo, stock, money, quick sale and cash up screens feel
- Dark mode: revisit in Phase 11
- Price changes and stock write offs are not alerted on yet, the audit trail and alerts come in Phase 9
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
  The attendant can see stock levels, so the closing stock count is only partly blind (D100). A count does not fix stock (D101). A closing count taken after the owner's cash up compares against the carried float.

## Notes for the next chat

Chunks 23 to 26 built the public storefront, the shared page with opt out and the browser cart (D068 to D077). The phases were swapped (D078). Chunks 27 to 29 built orders, delivery fees and the seller orders screen (D080 to D083). Chunks 30a and 30b added the Soko Street look, About text and new arrivals (D079, D084 to D086). Chunk 31 added the buyer order lookup (D087) and Chunk 32 seller notifications through a WhatsApp number (D088). Chunk 33 added M-Pesa payment recording (D089). Chunk 34 added payment instructions, hand over and the code waiting badge (D090, D091). Chunk 35 added cash payments, expenses and the daily summary (D092, D093). Chunk 36 added quick sales that reduce stock, the owner only cash up with a carried over float, the day lock on cash writes and the undo of the latest cash up (D094 to D097), with 122 database checks.

Next is Chunk 37, the attendant closing cash count (D099), seen only by the owner beside the cash up. Then Chunk 38, the blind physical stock count (D098).
