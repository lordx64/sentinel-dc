# Sentinel-DC — Privacy and Legal Impact

This document is written for trust & safety reviewers, legal/privacy counsel, and regular Codex users. It separates **what the client code confirms**, **what was observed on one machine**, and **what remains unknown**.

## 1. One-page summary

Sentinel-DC is a device-attestation and integrity-state system in the Codex desktop app. Its purpose is consistent with anti-abuse / anti-fraud: prove that requests come from a genuine, unmodified Apple device running a genuine Codex build, and carry a server-issued integrity state across requests.

It is **not** a content-inspection system. The DeviceCheck envelope contains a token and a small set of display/locale signals. The rest of the app's telemetry (Sentry, Statsig, OTel, CES logs, CLI analytics) is broader and should be reviewed separately.

## 2. What Sentinel-DC collects

### 2.1 Inside the `attestation/generate` envelope (macOS arm64 only)

| Field | Example / source | Notes |
| --- | --- | --- |
| `token` | Apple DeviceCheck token, ~2.2 KB raw / ~3 KB base64 | Opaque, device- and app-bound; validated server-side with Apple. |
| `bundle_id` | `com.openai.codex` (Prod) | Build-flavor-specific. |
| `f.schemaVersion` | `1` | Envelope schema. |
| `f.preferredLanguages` | e.g. `["en-US"]` | Up to 16 languages, 64 chars each. |
| `f.locale` | e.g. `en_US` | 64 chars. |
| `f.timezone` | e.g. `Africa/Casablanca` | 64 chars. |
| `f.screenSizeSum` | `width + height` of primary display | Integer. |
| `f.screenScale` | backing scale factor | Integer or float. |
| `f.appSessionId` | random UUID per app launch | Correlation ID for the session. |
| `t` | DeviceCheck latency in ms | Float64. |

### 2.2 Outside the envelope

- `_devicecheck` cookie on `chatgpt.com` (encrypted at rest by Chromium/Keychain; 1-day expiry; refreshed on `oai-did` change or near expiry).
- `x-sentinel-dc: {"token":"…"}` and `OAI-Package-Name` on selected requests.
- `X-OAI-IS: ois1.<seg1>.<seg2>.<seg3>` on OpenAI requests when integrity state is present.
- `X-OAI-IS-Update` response header drives state rotation.
- `__Secure-oai-is` cookie and `X-OAI-IS-Delivery-*` metadata in the webview.
- `oai-did` device identifier already used by ChatGPT web/desktop.

### 2.3 What is *not* in the Sentinel-DC envelope

No file paths, usernames, hostnames, process lists, installed apps, hardware serials, keychain contents, chat text, or screen contents. This is narrower than `umber-finch`'s 136-field report.

## 3. What else leaves the machine (separate channels)

| Channel | Endpoint | Data confirmed in code | Toggle found? |
| --- | --- | --- | --- |
| DeviceCheck registration | `POST https://chatgpt.com/backend-api/devicecheck` | `bundle_id`, `device_token` | No dedicated toggle; tied to `analytics`/feature flag. |
| Integrity state | `X-OAI-IS` on OpenAI requests | Opaque `ois1.*` token | No dedicated toggle. |
| CLI attestation | `https://chatgpt.com/backend-api/vs` | Envelope from `attestation/generate` | No dedicated toggle. |
| Sentry | `o33249.ingest.us.sentry.io` | Error/crash events, breadcrumbs, user id, auth method, account id, minidumps (0.1% prod) | Disabled when `analytics.enabled = false` (main/worker init gated). |
| Statsig | `ab.chatgpt.com`, `api.oaistatsig.com`, `statsigcdn.openai.com`, `chatgpt.com/ces/v1/rgstr` | Stable ID, gate/config evaluations, custom platform/app version | Feature flags may still evaluate; event logging depends on analytics. |
| OTel metrics | `https://ab.chatgpt.com/otlp/v1/metrics` | Metrics with `statsig-api-key` header | CLI `[otel]` / `[analytics]` config. |
| OTel traces | `https://chatgpt.com/backend-api/o11y/v1/traces` | Trace spans, only if `otel.trace_exporter` enabled | `[otel] trace_exporter`. |
| CES/Datadog logs | `https://chat.openai.com/ces/v1/telemetry/intake` | Log lines with message, level, logger, app session id, platform, user id/auth method, build/version | `[analytics] enabled = false`. |
| CLI analytics events | `/codex/analytics-events/events` | App-used, requests, plugin use, notifications, tool calls, guardian events, accepted-line fingerprints | `[analytics] enabled = false`; app-server `--analytics-default-enabled`. |
| Sentry breadcrumbs | same DSN | Console errors/warnings; observed breadcrumbs contained Statsig URLs including SDK keys | Gated by analytics. |

### 3.1 Sentry

- Sends error/crash events, breadcrumbs (warn/error only), tags, user id, auth method, account id, release, environment, build number, and crashpad minidump metadata.
- **Minidumps can contain process memory.** In Prod, attachment upload is sampled at 0.1%; non-Prod always. This is the highest-risk data category because memory can contain prompt text or tokens.
- Breadcrumbs are truncated to 2 KiB and 20 keys, but the observed local scope already contained full Statsig URLs with SDK keys and console error text.

### 3.2 Statsig

- Persistent `statsig-stable-id` in `statsig-state.json`.
- Feature-gate and dynamic-config evaluations. Gate names are hashed in the response, but the client still sends its stable ID and app/platform metadata.
- Client SDK keys are public identifiers; anyone can query `initialize` with them. They are not credentials.

### 3.3 OTel metrics/traces

- Metrics go to `ab.chatgpt.com/otlp/v1/metrics` with the CLI Statsig key. The endpoint accepted a dummy POST with `202`.
- Traces are opt-in via `otel.trace_exporter` and go to `/backend-api/o11y/v1/traces` with auth. `CODEX_OTEL_TRACES_ENDPOINT` is restricted to loopback.
- `[otel]` has `log_user_prompt` and `log_agent_responses` options. If enabled, prompt/response content can be exported. Defaults were not verified on this machine; treat as a configuration risk.

### 3.4 CES/Datadog log sink

- Sends application log lines with `codex.app_session_id`, platform, build/version, and `usr: {id, authMethod}`.
- Log lines can contain file paths, error stacks, and request metadata. In the local logs, failed requests logged header **names** (not values) and URLs.
- `dd-api-key` is literally `dummy-token`; CES is a proxy, not direct Datadog ingestion.

### 3.5 CLI analytics events

- Event methods include `track_request`, `track_app_used`, `track_plugin_used`, `track_notification`, `track_collab_tool_call`, `track_guardian_v2_event`, `track_plugin_measurements`, `track_guardian_session_event`, and `accepted_line_fingerprint_event_requests`.
- `accepted_line_fingerprints` is notable: it implies hashed/fingerprinted accepted code lines are sent. Exact payload was not fully reversed; treat it as potentially code-derived metadata.
- Desktop app-server is launched with `--analytics-default-enabled`, so analytics is on by default for this first-party use case.

### 3.6 Local files (not exfiltration, but privacy-relevant)

- `~/.codex/auth.json` holds OAuth tokens (access, refresh, id) and account id.
- `~/.codex/installation_id` holds a persistent installation UUID.
- `~/.codex/.codex-global-state.json` holds window bounds, project paths, remote-control installation id, and other desktop state.
- `~/Library/Application Support/Codex/Default/Cookies` holds `_devicecheck`, `oai-sc`, `_puid`, Cloudflare cookies.
- `~/Library/Application Support/Codex/sentry/scope_v3.json` holds the last Sentry scope, including user/account ids and breadcrumbs.

## 4. Where it goes

| Destination | Operator | Purpose |
| --- | --- | --- |
| `chatgpt.com/backend-api/devicecheck` | OpenAI (Cloudflare front) | Register DeviceCheck token, set `_devicecheck` cookie. |
| `chatgpt.com/backend-api/vs` | OpenAI | CLI attestation exchange (literal in binary; observed 404 on test account/build). |
| `chatgpt.com/backend-api/o11y/v1/traces` | OpenAI | OTel traces when enabled. |
| `chatgpt.com/backend-api/codex/analytics-events/events` | OpenAI | CLI analytics events. |
| `ab.chatgpt.com` | OpenAI (Cloudflare) | Statsig initialize, OTLP metrics. |
| `api.oaistatsig.com`, `statsigcdn.openai.com` | OpenAI/Statsig | Statsig register/config. |
| `o33249.ingest.us.sentry.io` | Sentry (Functional Software) | Error/crash ingestion. |
| `chat.openai.com/ces/v1/telemetry/intake` | OpenAI | CES log proxy to Datadog-style intake. |

TLS certificates observed during probes: Let's Encrypt for `chatgpt.com`/`ab.chatgpt.com`, DigiCert for Sentry, Google Trust Services for Statsig endpoints.

## 5. Legal / compliance considerations

1. **Purpose limitation and transparency.** DeviceCheck is a device-level attestation signal. It is pseudonymous but can be stable per device/app until Apple rotates it. Legal should treat it as device-related personal data in jurisdictions where device identifiers are personal data.
2. **Legal basis.** If used for fraud prevention / security, legitimate-interest or contract-necessity analyses are typical, but transparency notices should mention device attestation and crash reporting.
3. **Third parties.** Apple (DeviceCheck), Sentry (error processing), Statsig (feature flags), and Datadog-style CES intake are involved. Data-processing agreements and sub-processor lists should cover them.
4. **Retention.** Client code does not reveal server retention. The `_devicecheck` cookie expires in 1 day locally; Sentry/CES/Statsig retention is server-side and unknown from the client.
5. **Cross-border / residency.** Requests go to `chatgpt.com`, `ab.chatgpt.com`, `oai*` domains, and Sentry US (`ingest.us.sentry.io`). Enterprise residency controls may affect some endpoints; not verified here.
6. **Minors / regulated data.** Minidumps and console breadcrumbs can incidentally capture user content. Organizations under HIPAA/FERPA/GDPR should treat crash reporting as a potential incidental-content channel.
7. **Consent and opt-out.** `[analytics] enabled = false` in `~/.codex/config.toml` disables the analytics-gated channels (Sentry init, CES, worker analytics). It is not clear whether it disables DeviceCheck registration/attestation; the feature flag `deviceAttestation` is separate. Verify per version.
8. **Windows/Linux.** DeviceCheck token generation is macOS-arm64-only. Windows gets error code 1; Linux feature flag is off. The CLI attestation path is cross-platform but depends on the desktop app's `attestation/generate` handler.

## 6. Trust & safety perspective

- **Strengths:** uses Apple's hardware-backed DeviceCheck; server validates token with Apple (400 on dummy token); integrity state uses compare-and-swap; token attachment is URL-allowlisted; non-OpenAI URLs are refused.
- **Weaknesses / review points:**
  - `devicecheck.node` is callable from any local process; it does not check caller signature. A local attacker who can run code as the user can mint tokens for the app's bundle ID. Server-side Apple validation still applies, but the addon is not a local trust boundary.
  - Client SDK keys (Sentry DSN, Statsig keys) are embedded and usable by anyone. This is normal for client SDKs but means the endpoints are not secret-gated.
  - `X-OAI-IS` is opaque; its contents and server-side meaning are not visible to the client.
  - The `/vs` exchange route was not confirmed on the test account (404), so the full CLI attestation chain is partially inferred from symbols/strings.
  - Sentry minidump sampling and breadcrumb content can capture more than intended if error paths include sensitive strings.

## 7. Regular-user guidance

- **What you can check:** `~/Library/Application Support/Codex/Default/Cookies` for `_devicecheck`; `~/Library/Logs/com.openai.codex` for request logs; `~/.codex/config.toml` for `[analytics]` / `[otel]`.
- **How to reduce telemetry:** add to `~/.codex/config.toml`:

```toml
[analytics]
enabled = false
```

  This is documented by the CLI itself (`--analytics-default-enabled` help text). It disables analytics-gated channels; it may not disable DeviceCheck attestation itself.
- **Do not** share `auth.json`, cookies, `scope_v3.json`, or `logs_2.sqlite` publicly — they contain tokens/ids/paths.
- **Do not** expect full opt-out of DeviceCheck without blocking the endpoint or not using the app; no user-facing toggle was found.

## 8. Comparison with Anthropic `umber-finch`

| | `umber-finch` (Claude Desktop) | Sentinel-DC (Codex Desktop) |
| --- | --- | --- |
| Mechanism | Encrypted `umber-finch.bin` with wasm VM, 153 native queries, 136-field report | Apple DeviceCheck token + CBOR signal map + server-issued integrity state |
| Trigger | 1p login, remote gate, 24h throttle | `attestation/generate` RPC, desktop-surface requests, feature flag default on |
| Local crypto | AES-256-GCM container keyed by server `grant` | Apple DeviceCheck (hardware-backed); CBOR envelope |
| Platform | Windows + macOS | macOS arm64 only for token; CLI cross-platform |
| Breadth | Very broad (debugger, VM, hooks, TPM, Defender, hosts file, etc.) | Narrow (token + locale/display/session signals) |
| Server validation | Grant/challenge/proof protocol | Apple DeviceCheck validation + opaque integrity state |
| User control | No personal switch found | `[analytics] enabled = false` for analytics; no DeviceCheck-specific switch found |

## 9. Open questions

- Server-side retention and use of DeviceCheck tokens and integrity state.
- Exact `/vs` request/response schema and whether it is account-gated.
- Whether `analytics.enabled = false` stops DeviceCheck registration/attestation in all paths.
- Windows/Linux runtime behavior (only static code paths analyzed).
- Contents of `ois1` segments (state id, signature, nonce) beyond format.
- Whether `log_user_prompt` / `log_agent_responses` default on or off.
- Whether `accepted_line_fingerprints` sends hashes of code lines and with what salt.

## 10. Recommendations

**For OpenAI (if reviewing):**
- Document DeviceCheck and integrity state in the privacy notice.
- Publish retention periods for Sentry/CES/Statsig/OTLP data.
- Consider a user-facing toggle for device attestation, or document that it is security-essential.
- Ensure minidump scrubbing covers prompt/token material.

**For enterprise/legal reviewers:**
- Treat Codex desktop as a telemetry-enabled client; review `[analytics]`, `[otel]`, and Sentry DSN egress.
- Include `chatgpt.com`, `ab.chatgpt.com`, `api.oaistatsig.com`, `statsigcdn.openai.com`, `o33249.ingest.us.sentry.io`, `chat.openai.com` in egress inventories.

**For security researchers:**
- Re-run `scripts/verify.sh` per release; hashes and bundle names change.
- Capture live traffic with a proxy to confirm which requests actually carry `x-sentinel-dc`, `X-OAI-IS`, and `x-oai-attestation` on a given account.
- Do not publish real DeviceCheck tokens or `_devicecheck` cookie values.
