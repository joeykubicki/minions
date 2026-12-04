# Playbook: Supabase → Neon

A checklist for moving a project from Supabase to Neon (Neon's database is now called Lakebase Postgres). The database copies across easily, since both are Postgres. The work is in everything Supabase provides around the database. Go through every section during the inventory, even ones that seem not to apply, and record "not used" with the evidence.

> **Provider facts below were checked against Neon's docs on 2026-12-04.** Both platforms change quickly. Before the plan relies on a fact, have `research-engineer` check it against the linked page. Sources are at the end.

## 1. Database
- [ ] **Postgres version.** Create the Neon project on the same major version as Supabase (Neon supports 14–18).
- [ ] **Which schemas to copy.** Copy the app's own schemas: `public` and any custom ones. Don't copy Supabase's internal schemas wholesale (`auth`, `storage`, `realtime`, `extensions`, `graphql`, `graphql_public`, `supabase_functions`, `vault`, `pgsodium`). Each has its own section below.
- [ ] **Foreign keys to `auth.users`.** Tables that point at Supabase's user table need a new target, usually the new auth system's user table, and a user-ID mapping if the IDs change. Find them: `grep -rn "auth.users"` in the migrations.
- [ ] **Roles and grants.** Supabase uses `anon`, `authenticated` and `service_role`. Restore with `--no-owner --no-acl`, then recreate only the grants the app needs.
- [ ] **Extensions.** Compare `select extname from pg_extension` on Supabase with Neon's supported list.
  - `pg_net` is **not available** on Neon.
  - `pgsodium` and `supabase_vault` aren't listed.
  - `pg_cron` runs only while the compute is awake, so scale-to-zero must be off.
  - `pgtap`, `pgcrypto`, `uuid-ossp`, `vector`, `pg_graphql` and `pg_session_jwt` are available.
- [ ] **Functions and triggers.** Look for functions in the app's schemas that call `auth.*`, `storage.*` or `net.*`. Each one needs rewriting.

## 2. Moving the data
Choose one:
- **Dump and restore** (small databases, a short write freeze is OK):
  - Use an unpooled Supabase connection string.
  - `pg_dump -Fc -v -d <supabase-url> --schema=public [--schema=<other> ...] -f dump.bak`
  - `pg_restore -d <neon-url> -v --no-owner --no-acl dump.bak`
  - Keep the dump until verification passes.
- **Logical replication** (bigger databases, or near-zero downtime):
  1. Supabase needs the IPv4 add-on, which may cost extra.
  2. Allow Neon's NAT gateway IPs under Supabase's network restrictions.
  3. Create the tables on Neon first, from a schema-only import.
  4. On Supabase: `CREATE PUBLICATION ... FOR TABLE ...`. On Neon: `CREATE SUBSCRIPTION ... CONNECTION '<direct supabase url>' PUBLICATION ...`.
  5. To cut over: stop writes, wait until `received_lsn` and `latest_end_lsn` in `pg_stat_subscription` match, then switch the connection string.
  - Logical replication doesn't copy **sequence values**. Set them with `setval` before Neon takes writes.
  - Neon removes replication slots that are inactive for about 40 hours.
- [ ] **Verify.** Compare row counts per table, and checksums or sampled rows on the important tables, between Supabase and Neon. Run the app's key queries against both.

## 3. Auth
- [ ] **Inventory.** Sign-in methods in use (password, magic link or OTP, OAuth providers, anonymous, phone, SAML), the number of users, and where user IDs are stored in the app's tables.
- [ ] **Choose the target.** Options are Neon's managed Better Auth (a Supabase-compatible API, with users stored in your database under `neon_auth`) or another provider. Record the choice as an ADR.
- [ ] **Users will have to sign in again.** Per Neon's docs:
  - Password users **can't** be moved, because the password hashing is incompatible. Plan for re-signup or a reset flow, and tell users ahead of time.
  - OAuth users sign in again.
  - Every session ends at cutover.
- [ ] **Unsupported on Neon's auth:** phone sign-in, SAML SSO and Web3. `updateUser()` can't change the password or email. Email verification must be built into the app. Anonymous sign-in isn't mentioned in the migration guide, so check it if the app uses it.
- [ ] **User IDs.** Both use UUIDs. Decide whether to keep the existing IDs or map old to new, and update every user-ID column and foreign key to match.

## 4. Row-level security
- [ ] List the policies (`select * from pg_policies`) and every use of `auth.uid()`, `auth.jwt()` and `auth.role()`.
- [ ] On Neon, row-level security based on the signed-in user applies to requests through the **Data API**. The `pg_session_jwt` extension provides the user's identity from the JWT (`auth.user_id()`). If the app queries from its own server instead, enforce access in the server code, and keep RLS as a second lock.
- [ ] Test policies early, before anything else. There were open `pg_session_jwt` issues in late 2026, e.g. "permission denied for schema auth" (neondatabase/pg_session_jwt#56).

## 5. Client code
- [ ] **`supabase-js` (`.from()`, `.rpc()`, `.auth.*`).** Neon's `@neon/neon-js` package has a Supabase-compatible client (`createClient` from `@neon/neon-js/supabase`) on a PostgREST-compatible Data API. Check the package's status and each call the app makes. The other option is to move queries to the server with Drizzle or a plain Postgres driver.
- [ ] **Other SDKs** (e.g. `supabase-swift`). Neon's docs don't mention a client for these. Plan an HTTP API layer, or call the Data API directly.
- [ ] **Environment variables.** Every place that holds a Supabase URL or key: hosting provider, CI, local `.env` files, mobile app config. The service-role key has no direct equivalent. Find out what it's used for.

## 6. Edge Functions
- [ ] List the functions and **everything that calls them**: the app's own clients, other apps, mobile apps, and outside webhooks (e.g. Stripe), whose URLs are configured in that service's dashboard.
- [ ] Choose the target: Neon Functions (Node.js 24) or the app's own host. Supabase functions run on Deno, so rewrite Deno-specific code: `Deno.env`, URL imports, `Deno.serve`.
- [ ] Repoint every caller, then keep the old URL working until no one calls it anymore.

## 7. Storage
- [ ] List buckets, object counts and sizes, public vs private buckets, signed-URL usage, and upload paths.
- [ ] Choose the target: Neon Object Storage (S3-compatible, 5 GiB maximum per file) or S3 or R2. Copy the objects, rewrite the upload and signed-URL code, and update stored file paths if they change.

## 8. Scheduled jobs, `pg_net`, Realtime
- [ ] **Cron jobs** (`select * from cron.job`, plus the dashboard). Recreate them as Neon scheduled function triggers, or as jobs on the app's host. `pg_cron` on Neon needs the compute always on.
- [ ] **`pg_net`** (database calls to HTTP endpoints). It isn't available on Neon. Move those calls into a function or the app.
- [ ] **Realtime.** Neon Realtime is in beta and makes read-only queries update live. It isn't a direct replacement for Supabase's row-change subscriptions, so check what the app needs.

## 9. Cutover and fallback
- [ ] **Old clients.** Mobile app versions already installed keep calling Supabase. Keep Supabase serving them until a minimum supported version, or a forced update, takes them off it.
- [ ] **Point of no return.** Usually the first write to Neon that isn't copied back to Supabase. Until then, rollback means switching the connection settings back.
- [ ] **Fallback period.** Keep the Supabase project read-only, not deleted, for a period the human sets. Take a final backup before deleting it.
- [ ] **Costs during overlap:** Supabase's IPv4 add-on, both providers running, and Neon compute kept awake for replication or `pg_cron`.

## Sources (checked 2026-12-04)
- Database move: https://neon.com/docs/import/migrate-from-supabase
- Logical replication from Supabase: https://neon.com/docs/guides/logical-replication-supabase-to-neon
- Auth and client migration: https://neon.com/docs/auth/migrate/from-supabase
- Feature comparison (storage, functions, realtime, cron): https://neon.com/guides/neon-vs-supabase
- Supported extensions: https://neon.com/docs/extensions/pg-extensions
- `pg_session_jwt`: https://neon.com/docs/extensions/pg_session_jwt and https://github.com/neondatabase/pg_session_jwt/issues
