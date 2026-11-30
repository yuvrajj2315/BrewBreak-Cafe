# BrewBreak Café — database-backed ordering application (academic project)

**Important:** This ZIP contains deployable source code, not a live configured service. No real order has been submitted or verified against a deployed Supabase instance. **Ordering is disabled by default.** Do not activate or publicise checkout until an authorised café operator can fulfil orders and has approved handling customer information.

## Files
- `public/index.html`: responsive customer storefront, cart, checkout and private order tracking
- `public/admin.html`: Supabase Auth admin sign-in, order processing and menu management
- `public/css/style.css`: original pastel café styles plus ordering UI
- `public/js/app.js`, `public/js/admin.js`: client interactions (no private keys)
- `netlify/functions/`: server API; Netlify builds and hosts these Node functions
- `supabase/schema.sql`: PostgreSQL tables, RLS and transactional order creation RPC
- `supabase/seed.sql`: original 113 menu products + 6 combos; repeatable seed
- `netlify.toml`, `package.json`, `.env.example`: hosting/configuration

## Set up Supabase
1. Create a Supabase project. Open **SQL Editor**, execute `supabase/schema.sql`, then `supabase/seed.sql`.
2. Under **Authentication → Users**, manually create an administrator user with a strong password and a verified email. Keep public sign-ups disabled unless needed for other services.
3. Find the new user's UUID, then run this in SQL Editor (replace the placeholder):
   `insert into public.admin_users(user_id) values ('YOUR_AUTH_USER_UUID');`
4. Never expose the service role key in the browser, public repository or screenshots. It belongs **only** in Netlify environment variables.
5. Confirm all tables have RLS enabled. No anonymous or normal authenticated table policies are installed; only the service-role-backed functions can access orders. Public access to `create_order` is revoked.

## Set up Netlify
1. Create a Netlify site using this project folder through a Git repository or Netlify CLI (`netlify deploy --build --prod`). **Netlify Drop of only `public/` cannot deploy Functions**; use a Git-based build or the Netlify CLI for this backend-enabled project.
2. In Netlify **Site configuration → Environment variables**, configure `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_ANON_KEY`, `ALLOWED_ORIGIN` (your exact production `https://...netlify.app` origin), and `ENABLE_ORDERING=false`. Make the variables available to Functions.
3. Deploy and open the storefront and `/admin.html`. The menu should load from Supabase; order placement should be disabled.
4. Confirm the café is authorised to accept and fulfil real orders. After obtaining approval, change `ENABLE_ORDERING=true` and redeploy. The system does **not** charge online; payment is **Pay at Counter** only.
5. Restrict access to the admin page by using Supabase Authentication and the `admin_users` allowlist. A valid Supabase login alone does not confer admin rights.

## End-to-end testing (only after configuration and authorisation)
1. Log in to `/admin.html`; set a test product available and verify the public menu reflects it.
2. Add two different products, adjust quantities and verify the estimated cart total.
3. Submit checkout with an authorised test name and phone. Confirm the UI shows an order number **only after** a successful database insert. Save the private tracking code.
4. In Supabase SQL Editor, inspect `orders` and `order_items`; verify unit prices and totals match database prices, not any client-submitted prices.
5. In the admin dashboard, accept → preparing → ready for pickup → completed. After each change, check tracking using both order number and private tracking code.
6. Try invalid quantity, unavailable product and tampered price requests. These must be rejected or server-priced. Try logging in as a non-admin user; access must be denied.
7. Test on mobile, tablet and desktop, including slow networks and backend failures.

## Security notes and limitations
- Order submission and admin mutations are handled by Netlify Functions. The client cannot specify order totals.
- PostgreSQL `create_order` validates products and computes total within a single database transaction, creating the order and line items atomically.
- Private tracking uses a cryptographically random 256-bit code; only its SHA-256 digest is stored in the database. The code is shown once after confirmation, and is not recoverable.
- Customer name, phone and instructions are personal data. Provide an appropriate privacy notice, retention policy, deletion process and authorised operator contact before accepting live orders. Restrict Netlify logs and Supabase access.
- Admin list loads the most recent 150 orders and computes UTC daily totals from that subset; for production-scale reporting use a dedicated database aggregation endpoint.
- Admin session is held in memory; refreshing requires signing in again. This is intentional to avoid persisting admin tokens in localStorage.
- Product illustrations are category emoji, not actual product photography. Replace with appropriately licensed product images before commercial launch.
- The deployment is **not verified live** until the complete checkout → database → admin → tracking workflow succeeds on the deployed site.

## Important version and catalogue notes
The existing pastel website supplied in this conversation is the source of truth for prices and branding. Its catalogue contains 113 menu products and 6 student combos, not the 61/7 requested in the later pasted prompt. To avoid silently inventing products or changing prices, this release retains the existing catalogue. The primary displayed tagline remains **Sip. Snack. Unwind.**, with **Your Break, Your Brew.** as the campaign theme. Update these only after confirming the group's approved final content.

## Idempotent checkout and status history
The browser creates one UUID per checkout attempt and retries with the same UUID after network failure. The server derives a stable private tracking token and the PostgreSQL `create_order` function checks the unique idempotency key. Status changes are committed atomically with a status-history row through `admin_change_status`. For a new project, run the included schema from scratch; for an existing database, migrate carefully rather than re-running `create table if not exists` to add missing columns.

## Security and deployment limitations
This is source code, not proof of live operation. No live Supabase project or Netlify site is connected in this package. Enable ordering only after the café is authorised to accept orders. Set `ALLOWED_ORIGIN` to the exact production site origin. The service role key must remain server-side. Production use additionally requires upstream rate limits / bot protection, privacy and retention notices, monitoring, backups, and operator acceptance testing. Product cards currently use category illustrations rather than verified photos for every product. Order totals are revenue/order-value summaries, not a cash-reconciled paid-sales report.


## Menu visibility when Supabase is not configured
The storefront first requests the authoritative menu from `/.netlify/functions/menu`. If the function or database is unavailable, it displays `public/data/menu-preview.json` as a clearly labelled **read-only academic catalogue**. The basket may be used for browsing, but checkout remains disabled. Once the Supabase database and Netlify environment variables are configured and the seed has been applied, the authoritative database menu is used automatically. Never use the preview catalogue to confirm or price real orders.
