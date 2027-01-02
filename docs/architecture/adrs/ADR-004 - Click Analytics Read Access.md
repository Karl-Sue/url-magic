# ADR-004: Click Analytics Read Access

Date: 02-Jan-2027

## Status

Accepted

## Context

Clicks are saved to Cosmos DB (ADR-001), but nothing reads them. The `/analytics` board needs an API that returns stats for a short link.

Anyone who receives a short link knows its code, so the code alone must not give access to its stats. There are no user accounts. The only identity is the guest session: an ID in a `guest_session` cookie, signed with HMAC-SHA256 using `SECRET_KEY`. That ID is saved on each link as `creatorId`. Click events do not store an owner.

## Decision

Add `GET /api/v1/analytics/{short_code}`, which returns stats for one link, only to the guest who created it.

- **Ownership:** verify the cookie signature, read the link by `short_code` (Redis, then Cosmos), and compare its `creatorId` with the session ID.
- **404 for every refusal:** missing link, expired link, missing or invalid cookie, and wrong owner all return the same 404, so the API does not reveal which links belong to someone else.
- **No owner on click events:** it would repeat the same value on every click, and existing clicks would not have it. The link already has it.
- **Stats in v1:** total clicks, clicks per day, countries, devices and referrers for the last 90 days, which is how long production keeps click events. Days are in UTC.
- **Counting:** one query reads the link's events from the last 90 days, and Python groups them. It stays in a single partition, because the container is partitioned by `/short_code`.
- **Bots count as clicks:** link previews from apps such as Slack and Facebook are included.
- **Refresh:** stats load once, and a button reloads them. There is no automatic refresh, because each load costs a database query.
- **Frontend URL:** `/analytics?code=<short_code>`. The site is a static export, so a `/analytics/[code]` route cannot be generated for codes that do not exist at build time.
- **Session continuity:** `/session/guest` keeps the ID of a valid existing cookie. Before this, it created a new ID on every call, and the frontend on `catbite.me` calls it on every page load because it cannot see cookies set by `api.catbite.me`.

## Consequences

- Clearing cookies, switching browsers, or changing `SECRET_KEY` loses access to stats permanently. This is accepted until there are user accounts.
- Links created without a valid session are saved as `anon_ip_<ip>`. They have no provable owner, so their stats cannot be viewed.
- Links created before the session fix may belong to an ID the browser no longer has. Their stats cannot be viewed.
- Terraform generates `SECRET_KEY` with `random_password`, so the value is stored in the Terraform state. Without it, the app falls back to the default in `core/config.py`, and anyone could forge a session.
- "Total clicks" means the last 90 days, not all time. The UI must say so.
- Click counts are higher than the number of real visitors, because bots are included.
- Stats stop being available when the link itself expires.
- Grouping in Python reads every event from the last 90 days, so cost and response time grow with clicks. If a link becomes too busy, cache the result in Redis for a short time, or store daily totals when clicks are saved.
- `/analytics` must be added to the exclusions of the Cloudflare Redirect Rule (ADR-002), or Cloudflare treats it as a short code.
