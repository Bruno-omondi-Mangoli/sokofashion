# Deployment

Live app: https://sokofashion.vercel.app

This project is one Next.js app with a Supabase backend, so there is no separate `api/` and `client/` deployment. The two layers are deployed like this:

- Instead of `api/`: the database functions, Row Level Security and storage rules, deployed as SQL migrations to the Supabase production project named prod.
- Instead of `client/`: the Next.js pages and server actions, deployed to Vercel.

## Environments

| Environment | Database                                   | Data               |
| ----------- | ------------------------------------------ | ------------------ |
| Local       | Supabase in Docker                         | Sample seed data   |
| Staging     | Supabase cloud project sokofashion-staging | Fake data only     |
| Production  | Supabase cloud project prod                | Labelled demo data |

Production is a separate Supabase project from staging, so tests and experiments never touch it.

## Steps taken

1. Supabase production project: created a second free project named prod.
2. Database: linked the project from the laptop and pushed all 22 migrations with `npx supabase db push`, running with `--dry-run` first. Migrations are the only way the database changes.
3. Auth settings in the Supabase dashboard: email confirmation switched on, site URL and redirect URLs set to the Vercel address. These are set in the dashboard because pushing the local config would overwrite the cloud site address.
4. Email: configured Brevo as the custom SMTP sender in the Supabase dashboard, so confirmation and password reset emails reach real users.
5. Vercel: imported the GitHub repository, added the environment variables listed in `.env.example` with the production Supabase values, and deployed from the `main` branch.
6. Every pull request also gets a Vercel preview build, and GitHub Actions runs two jobs (Checks and Database tests) before merging.
7. Checked the live app: sign up, email confirmation, login, and the health check at `/api/health`.

## Issues and how they were resolved

- Confirmation emails did not reach real users. The built-in Supabase email sender only delivers to organization team members and has a very low limit. Resolved by connecting Brevo as custom SMTP (decision D036).
- No other problems occurred during the Vercel deployment.

## Known limits

- The seed script refuses to run outside the laptop (decision D054), because it creates accounts with a known password. Production demo data was therefore created through the app itself.
- Hosting is on free plans: Vercel Hobby and Supabase free. Both must be upgraded before any shop pays real money.
- No custom domain yet. The address is a vercel.app subdomain.
- The Brevo free plan has a daily email limit, and without a custom domain, confirmation emails may land in spam.
- Expired orders are released when a team member opens the orders list or someone places an order. A scheduled job is planned for the hardening phase.

## Redeploying

1. Merge a pull request into `main` only when both CI checks are green.
2. If the pull request added a migration, run `npx supabase db push --dry-run`, read the output, then run `npx supabase db push` against the linked project.
3. Vercel builds `main` automatically. Check `/api/health` afterwards.
