# ADR-001: Message Queue for Click Analytics

Date: 17-Dec-2026

## Status

Accepted (backfilled; implemented in commit `cd82ce8`)

## Context

Every redirect (`GET /{short_code}`) should record a click (country, referrer, device). Writing to Cosmos DB inside the redirect would add latency to the hot path and make redirects fail when Cosmos is slow or unavailable. Analytics are not critical: losing an occasional click is acceptable, but a slow or failing redirect is not.

## Decision

Decouple click recording from the redirect with an Azure Storage Queue (`click-events`).

- **Producer:** the redirect route builds a `ClickEvent` and awaits `QueueService.enqueue_click` (base64 JSON) before returning the 302. Send failures are logged and swallowed, so a queue outage never breaks redirects.
- **Consumer:** an Azure Functions `queue_trigger` in `function_app.py` validates the message and writes it to the Cosmos analytics container (partition key `/short_code`).
- **Delivery:** at-least-once. Writes are idempotent: `event_id` is used as the Cosmos `id`, and duplicates are skipped.
- **Storage Queue over Service Bus:** we already have a storage account (Functions requires one, Azurite locally). We need no ordering, sessions or topics, so Storage Queue is cheaper and simpler.

## Consequences

- Redirects do not depend on Cosmos availability for analytics.
- Analytics are eventually consistent and may lose clicks if a send fails. This is accepted.
- Producer and consumer both read the `AzureWebJobsStorage` setting, so they always use the same storage account.
- The queue send is on the redirect's critical path (a few ms). FastAPI `BackgroundTasks` was dropped: the Functions ASGI wrapper waits for it before returning the response anyway (verified: a 3s sleep in `enqueue_click` delayed the 302 by 3s). Fire-and-forget (`asyncio.create_task`) was rejected because the worker may be frozen after the response, losing clicks.
- A slow (not down) queue would slow redirects. Add a short timeout around the send if latency metrics show it.
- Country comes only from `cf-ipcountry`, which Cloudflare (proxied DNS) sets on every request. APIM is still reachable directly at `*.azure-api.net`, so callers that bypass Cloudflare can spoof it. This is addressed by ADR-002 (Cloudflare Authenticated Origin Pulls).
- Messages that fail 5 times move to `click-events-poison`. Detect them with an Application Insights log alert on `process_click_event` failures; no code needed.
- If redirect volume grows, consider emitting clicks as structured logs shipped by a log pipeline, which takes them off the hot path entirely.
