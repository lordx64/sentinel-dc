# Press Kit

## One-liner

OpenAI's Codex desktop app ships **Sentinel-DC**, a DeviceCheck-based device-attestation system that is narrower than Anthropic's `umber-finch` but still ties device identity to the account.

## Key facts

- App: `/Applications/ChatGPT.app`, bundle `com.openai.codex`, version `26.928.20755`, build `12246`.
- Native addon: `Contents/Resources/native/devicecheck.node` (106,272 bytes, SHA-256 `be8b763b…`).
- Mechanism: Apple DeviceCheck token + CBOR envelope `v1.<base64url>` + server-issued `ois1.*` integrity state.
- Signals in envelope: schema version, preferred languages, locale, timezone, screen size sum, screen scale, app session UUID, latency.
- Transport: `POST /backend-api/devicecheck`, `x-sentinel-dc`, `OAI-Package-Name`, `X-OAI-IS`, `X-OAI-IS-Update`, `x-oai-attestation`.
- Platform: token generation only on macOS arm64. Intel Mac error `2`; Windows/Linux error `1`; Linux feature flag off.
- Separate telemetry: Sentry (DSN embedded, 0.1% minidump upload in prod), Statsig (3 client keys), OTel metrics/traces, CES/Datadog log intake, CLI analytics events.
- Opt-out found: `[analytics] enabled = false` in `~/.codex/config.toml` (disables analytics-gated channels; not confirmed to disable DeviceCheck).
- No encrypted wasm VM, no 153 native queries, no 136-field report, no debugger/hook checks.

## Numbers

- `app.asar`: 538,253,308 bytes · SHA-256 `2301fba40bd8fa237ccdb1369363e1deefaf27953da2d767d428225d5e9eedee`
- `devicecheck.node`: 106,272 bytes · SHA-256 `be8b763bd00fc286e32fa7b6ffe43cc13414bcfdb68285c5b35dd35d2a869bab`
- `codex` CLI: 240,167,616 bytes · SHA-256 `ccd1b9441d35ce30102059c78514a125d676e6765ea1d001033e8cbe88718314`
- Token: ~3,004 base64 chars / ~2,251 raw bytes / ~20 ms generation on Apple Silicon.
- Cookie: `_devicecheck`, 1-day expiry, refreshed on `oai-did` change or near expiry.

## Suggested headline

> **OpenAI's Codex app has its own umber-finch — and it's called Sentinel-DC**

## Suggested subhead

> A DeviceCheck-based attestation stack with a CBOR envelope, a server-issued integrity token, and a much smaller data footprint than Anthropic's wasm VM.

## Quotes / hooks

- "It's real, it's active, and it's much less invasive than umber-finch."
- "The native addon will mint a token for any local process — the server is the trust boundary."
- "No encrypted wasm VM. Just plain JS, one native addon, and Apple's DeviceCheck."

## Links

- Repo: `https://github.com/lordx64/sentinel-dc` (private at time of writing)
- Technical analysis: `docs/technical-analysis.md`
- Privacy impact: `docs/privacy-impact.md`
- Hashes: `evidence/hashes.txt`
