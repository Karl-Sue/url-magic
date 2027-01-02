# ADR-003: Free Failure Monitoring for Click Analytics

Date: 29-Dec-2026

## Status

Proposed

## Context

Click analytics (ADR-001) can fail silently in two places:

- **Consumer:** `process_click_event` throws (bad message, Cosmos error, missing `COSMOS_ANALYTICS_CONTAINER`). The runtime retries 5 times, then moves the message to `click-events-poison`. Each try is one failed row in the App Insights `requests` table.
- **Producer:** `enqueue_click` swallows send errors so redirects keep working. The only trace is a log line (`Failed to enqueue click` / `Unexpected error enqueuing click`) in `traces`.

Losing an occasional click is acceptable. What matters is noticing when analytics is broken as a whole. The budget is $0: log alert rules (`scheduled_query_rules_alert_v2`) are billed per rule per month, so they are out.

## Decision

Use only free App Insights features. No paid alert rules.

1. **Failure Anomalies (smart detection):** an `azurerm_monitor_smart_detector_alert_rule` (`FailureAnomaliesDetector`) plus an email action group, both in the `azure_function` module. It emails when the failure rate in `requests` rises abnormally, which includes queue-triggered runs. The Portal only creates this rule automatically when App Insights is created in the Portal, so Terraform has to create it here. The recipient is `alert_email` in `terraform.tfvars`, which is not committed.
2. **Weekly manual check:** App Insights → Failures (consumer), and Logs with:
   ```kusto
   traces
   | where message startswith "Failed to enqueue click"
      or message startswith "Unexpected error enqueuing click"
   ```
3. **Daily ingestion cap:** `daily_data_cap_in_gb = 0.1` on `azurerm_application_insights`. That's about 3 GB a month at most, under the free 5 GB, so a log loop or bot traffic can't create a bill.

Sampling (`host.json`) stays at the defaults. It only starts at about 20 items per second, far above current traffic.

## Consequences

- Monitoring costs $0. Within the free 5 GB a month and 90-day retention, App Insights itself is free.
- Failure Anomalies is ML-based. At low traffic it may react slowly or not at all, so the weekly manual check is the real safety net.
- Producer failures (lost clicks) have no alert. They are only found by the manual query. This is accepted, because analytics is not critical.
- The manual query matches log text. Rewording those log lines in `queue_service.py` breaks it silently.
- When the daily cap is hit, telemetry stops until the next day, and Failure Anomalies goes blind for the rest of that day. This is accepted.
- **Upgrade path (paid, about $1–3 a month):** when analytics becomes important or traffic grows, add two `azurerm_monitor_scheduled_query_rules_alert_v2` rules in the `azure_function` module, with an email action group:
  - Consumer: `requests | where operation_Name == "process_click_event" and success == false`
  - Producer: the `traces` query above
  - Both run hourly (`PT1H` frequency and window), with `Count > 10`, 1 of 1 failing periods, severity 2, and `auto_mitigation_enabled = true`, so you get one email on fire and one on resolve rather than one per run.
  - `> 10` counts rows, not messages: 1 bad message is 5 rows, so it takes 2 or more bad messages an hour to fire. This ignores one-off failures and still catches systemic breakage. It also misses breakage at very low traffic (1 click an hour), which is acceptable.
  - At higher traffic, add `"samplingSettings": { "excludedTypes": "Request" }` to `host.json` so sampling doesn't undercount failed rows.
