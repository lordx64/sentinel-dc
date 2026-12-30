# Server probes (2026-12-30, UTC)

All probes used dummy values. No real DeviceCheck token, cookie, or account data is recorded here. Authenticated probes used the local Codex access token transiently; the token is not stored in this repo.

## Unauthenticated

| Method | URL | Status | Body |
| --- | --- | --- | --- |
| POST | `https://chatgpt.com/backend-api/devicecheck` `{bundle_id, device_token:"invalid"}` | 401 | `{"detail":"Unauthorized"}` |
| POST | `https://chatgpt.com/backend-api/vs` | 404 | `{"detail":"Not Found"}` |
| POST | `https://chatgpt.com/backend-api/codex/analytics-events/events` | 401 | `{"detail":"Unauthorized"}` |
| GET | `https://ab.chatgpt.com/otlp/v1/metrics` | 403 | `RBAC: access denied` |
| GET | `https://ab.chatgpt.com/v1/initialize` | 403 | `RBAC: access denied` |
| GET | `https://api.oaistatsig.com/v1/rgstr` | 403 | `RBAC: access denied` |
| GET | `https://statsigcdn.openai.com/v1/download_config_specs/client-MkRule….json` | 401 | `{"code":401,"reason":"Unauthorized"}` |
| GET | `https://chat.openai.com/ces/v1/telemetry/intake` | 405 | `{"detail":"Method Not Allowed"}` |
| OPTIONS | `https://chatgpt.com/backend-api/devicecheck` | 405 | `allow: POST`; sets Cloudflare cookies |
| GET | Sentry envelope URL | 404 | HTML 404 |

## Authenticated (local Codex token, dummy payloads)

| Method | URL | Status | Body |
| --- | --- | --- | --- |
| POST | `/backend-api/devicecheck` `{bundle_id:"com.openai.codex",device_token:"invalid"}` | 400 | `{"error":"Failed to validate device check for iOS"}` |
| POST | `/backend-api/vs` `{}` or `{"token":"invalid"}` | 404 | `{"detail":"Not Found"}` |
| GET | `/backend-api/vs`, `/vs/attestation`, `/vs/verify`, `/attestation`, `/codex/attestation` | 404 | `{"detail":"Not Found"}` |
| POST | `/backend-api/codex/analytics-events/events` `{}` | 400 | validation error: `events` field required |
| GET | `/backend-api/me` | 200 | user object (redacted) |

## Statsig initialize with embedded client keys

`POST https://ab.chatgpt.com/v1/initialize` with `statsig-api-key` header and dummy user:

| Key | Status | Gates | Dynamic configs | Layers |
| --- | ---: | ---: | ---: | ---: |
| `client-2YS4VM2IdtjR2ryhC1yTotNzJqoYSn8OBOINHuBmjEm` (desktop) | 200 | 6 | 2 | 0 |
| `client-MkRuleRQBd6qakfnDYqJVR9JuXcY57Ljly3vi5JVUIO` (CLI) | 200 | 184 | 454 | 68 |
| `client-sYWqzCYMRkUg4DqqiZcR5DGTNl2iD7zNJY0HoeDLzxR` (webview) | 200 | 1351 | 2955 | 650 |

Keys are public client SDK keys, not secrets.

## OTLP metrics

`POST https://ab.chatgpt.com/otlp/v1/metrics` with `Content-Type: application/json`, `statsig-api-key: client-MkRule…`, body `{}`:

```text
HTTP/2 202
{"success":true}
```

## CES intake

`POST https://chat.openai.com/ces/v1/telemetry/intake?ddforward=…` with `text/plain` body `[]`:

```text
HTTP/2 500
{"ok":false,"error":"invalid telemetry payload"}
```

## Sentry

`POST https://o33249.ingest.us.sentry.io/api/4510999349821440/envelope/?sentry_key=6719eaa18601933a26ac21499dcaba2f&sentry_version=7` with a dummy envelope:

```text
HTTP/2 429
{"detail":"Sentry dropped data due to a quota or internal rate limit being reached. …"}
```

The DSN is valid and rate-limited; it is a public client key.

## TLS

| Host | Issuer | Not after |
| --- | --- | --- |
| `chatgpt.com` | Let's Encrypt YE2 | 2027-03-28 |
| `ab.chatgpt.com` | Let's Encrypt YE2 | 2027-03-28 |
| `o33249.ingest.us.sentry.io` | DigiCert Global G2 | 2027-02-20 |
| `api.oaistatsig.com` | Google Trust Services WE1 | 2027-02-01 |
| `statsigcdn.openai.com` | Google Trust Services WE1 | 2027-02-10 |

## DNS

- `chatgpt.com`, `ab.chatgpt.com` → Cloudflare (`172.64.155.209`, `104.18.32.47`)
- `o33249.ingest.us.sentry.io` → `34.160.81.0`
- `api.oaistatsig.com` → `172.64.145.103`, `104.18.42.153`
- `statsigcdn.openai.com` → `172.64.150.96`, `104.18.37.160`

## Notes

- `/backend-api/devicecheck` responds `Failed to validate device check for iOS` even for the macOS bundle; Apple's DeviceCheck validation endpoint is shared.
- `/backend-api/vs` returned 404 for this account/build on all tested methods/paths. The literal URL is present in the CLI binary; the route may be gated, version-dependent, or require a different sub-path/body.
- OTLP endpoint accepted a dummy metric payload with the CLI Statsig key and returned `202`.
