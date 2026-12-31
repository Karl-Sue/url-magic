# ADR-002: Origin Protection via Cloudflare Authenticated Origin Pulls

Date: 17-Dec-2026 (Accepted 20-Dec-2026)

## Status

Accepted

## Context

APIM was reachable directly at `*.azure-api.net`, which let callers bypass Cloudflare's WAF and DDoS protection and spoof headers the app trusts, such as `cf-ipcountry` (see ADR-001). An IP allowlist of Cloudflare ranges was considered but needs updating whenever Cloudflare changes its ranges.

Before this change, `catbite.me` never proxied to APIM. A Cloudflare Redirect Rule sent a 302 to the APIM URL, so the browser called APIM directly. The frontend also called the APIM URL directly.

## Decision

Route all API traffic through Cloudflare, and use Authenticated Origin Pulls (mTLS) so that APIM only accepts requests from our Cloudflare zone.

```
catbite.me/*        → SWA (frontend), proxied
catbite.me/<code>   → Redirect Rule 302 → api.catbite.me/api/v1/<code>
api.catbite.me/*    → APIM custom domain, proxied, mTLS-enforced
```

- **API hostname:** `api.catbite.me` is a proxied CNAME to APIM, configured as an APIM custom domain with a Cloudflare Origin CA certificate. The frontend uses `NEXT_PUBLIC_API_URL=https://api.catbite.me/api/v1`, set in `client/.env.production`.
- **Short links:** the Cloudflare Redirect Rule redirects `catbite.me/<path>` with a 302 to `https://api.catbite.me/api/v1/<path>`, skipping frontend paths (`/`, `/_next`, `/icons`, `/images`, `/animations`, `/favicon.ico`). We use 302 rather than 301 so that browsers don't cache the redirect and every click reaches the API to be counted.
- **Client certificate:** our own self-signed leaf certificate (`CA:FALSE`), valid for 2 years, uploaded as a zone-level custom AOP certificate. Cloudflare's shared certificate is not used, because every Cloudflare customer presents it.
- **Validation:** APIM has "Request client certificate" enabled. A `validate-client-certificate` policy at the **All APIs** level matches the certificate thumbprint, so future APIs are covered automatically.
- **TLS:** Cloudflare SSL mode is set to Full (strict).
- **Secrets:** the private keys are never committed and live in a password manager or Key Vault. Changes use a short-lived (7-day) Cloudflare API token scoped to `catbite.me` with Zone · SSL and Certificates · Edit, deleted after use.
- **Terraform boundary:** Terraform manages only `client_certificate_enabled = true` on APIM. The `api.catbite.me` custom domain, its Origin CA certificate and the All APIs `validate-client-certificate` policy are **managed manually in the Portal** (decided 31-Dec-2026). Bringing the custom domain into Terraform would put the Origin CA `.pfx` and its password into the state, or add a Key Vault just for one certificate.
- **Rotation is manual:** about 10 minutes every 2 years, with a calendar reminder 30 days before expiry. Automating it would need a long-lived token with SSL edit rights in CI, which is the larger risk.

### Rotation steps

1. Create a 7-day API token (see above).
2. Generate the new certificate: `openssl req -x509 -newkey rsa:2048 -sha256 -days 730 -nodes -keyout cf-aop.key -out cf-aop.pem -subj "/CN=cloudflare-aop.catbite.me" -addext "basicConstraints=critical,CA:FALSE" -addext "keyUsage=critical,digitalSignature" -addext "extendedKeyUsage=clientAuth"`. Cloudflare rejects a CA certificate, which OpenSSL's `-x509` produces by default, with error 1412 "Missing leaf certificate".
3. Add the new thumbprint as a second `<identity>` in the All APIs policy. Both certificates are now accepted.
4. Upload the new certificate to Cloudflare (`POST /zones/{zone_id}/origin_tls_client_auth`) and wait until it is `active`.
5. Check that `https://api.catbite.me/api/v1/health` returns 200.
6. Remove the old thumbprint from the policy and delete the old certificate in Cloudflare.
7. Store the new key in the secret store, delete local copies and the token, and set the next reminder.

## Consequences

- Direct calls to `*.azure-api.net` get a 403 (verified). `cf-ipcountry`, rate limiting and the Safe Browsing and SSRF checks can no longer be bypassed.
- AOP is free on all Cloudflare plans, and APIM client certificate validation is built in.
- An expired client certificate takes the API offline. Rotating before expiry is mandatory. The Origin CA certificate on `api.catbite.me` is valid for 15 years.
- A 2-year validity means a leaked key stays usable for longer. This is accepted in exchange for fewer rotations, given that only Cloudflare and APIM ever see the certificate.
- Short links take two redirects (`catbite.me` → `api.catbite.me` → target). This costs tens of milliseconds and is accepted. A Cloudflare Worker could bring it back to one.
- The Redirect Rule is an exclusion list: any new top-level frontend route must be added to it, or it is treated as a short code. Matching on the short-code pattern with a regex would avoid this, but regex matching isn't available on the free plan.
- APIM uses catch-all operations, and FastAPI does the routing, so APIM cannot apply different policies to different endpoints. Import the OpenAPI spec if that is ever needed.
- The APIM Custom domains page saves all hostnames as one setting. Saving while an update is still applying can drop a domain, so save once and wait.
- The Function App's own URL is not covered by this; the function key, held only by APIM, protects it.
- Local development is unaffected.
- Manual Portal resources survive `terraform apply`, but Terraform does not rebuild them. Recreating APIM means re-adding the custom domain, the certificate and the All APIs policy by hand, following this ADR.
- `client_certificate_enabled` must stay `true` in Terraform. A plan showing `true -> false` would make APIM stop requesting the client certificate, so every request would fail validation and return 403. This happened once, in the 30-Dec-2026 plan, and was caught before apply.
- Never add a partial `hostname_configuration` block to the Terraform APIM resource. Azure treats the custom domains as one setting, so a partial block would replace them all and drop `api.catbite.me`.
