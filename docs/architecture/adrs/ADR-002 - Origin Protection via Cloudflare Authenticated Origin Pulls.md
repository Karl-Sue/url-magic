# ADR-002: Origin Protection via Cloudflare Authenticated Origin Pulls

Date: 17-Dec-2026

## Status

Proposed

## Context

Traffic flows Cloudflare (proxied DNS) → APIM → Azure Functions. APIM is also reachable directly at `*.azure-api.net`, which lets callers bypass Cloudflare's WAF and DDoS protection and spoof headers the app trusts, such as `cf-ipcountry` (see ADR-001). An IP allowlist of Cloudflare ranges was considered but needs updating whenever Cloudflare changes its ranges.

## Decision

Use Cloudflare Authenticated Origin Pulls (mTLS) so that APIM only accepts requests that present our client certificate.

- **Certificate:** our own self-signed client certificate, uploaded as a zone-level custom AOP certificate. Cloudflare's shared certificate is not used, because every Cloudflare customer presents it.
- **Validation:** an APIM inbound policy, `validate-client-certificate`, matches the certificate thumbprint. Possession of the private key is proven by the TLS handshake. We use no CA because a single certificate does not need one.
- **TLS:** Cloudflare SSL mode is set to Full (strict).
- **Secrets:** the private key is never committed and lives in a password manager or Key Vault.

## Consequences

- Only requests through our Cloudflare zone reach APIM, so `cf-ipcountry`, rate limiting and the Safe Browsing and SSRF checks can no longer be bypassed.
- AOP is free on all Cloudflare plans, and APIM client certificate validation is built in.
- The certificate expires after 1 year. An expired certificate takes the whole site offline. Rotate before expiry: add the new thumbprint to the APIM policy, upload and activate the new certificate in Cloudflare, then remove the old thumbprint.
- The Function App's own URL is not covered by this; the function key, held only by APIM, protects it.
- Local development is unaffected.
