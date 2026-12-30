# Threat Model

## Assets

- DeviceCheck token (device/app attestation).
- `_devicecheck` cookie (server-issued registration).
- `X-OAI-IS` integrity state token.
- `x-oai-attestation` token from the `/vs` exchange.
- Sentry/CES/Statsig/OTel telemetry payloads.
- Local Codex credentials (`~/.codex/auth.json`) and logs.

## Trust boundaries

| Boundary | Trusted? | Notes |
| --- | --- | --- |
| Renderer → main process | Partial | Renderer sets `X-OpenAI-Attach-*` control headers; main strips them and enforces URL allowlists. A compromised renderer could request auth/token attachment only for allowed OpenAI URLs. |
| Main process → `devicecheck.node` | Local | Addon does not verify caller signature or entitlements. Any process running as the user can load it and call `generateToken()`. |
| Client → OpenAI backend | TLS + bearer auth | DeviceCheck token is validated server-side with Apple; invalid token returns 400. |
| Client → Sentry/Statsig/OTLP/CES | TLS | Client SDK keys are public; endpoints are not secret-gated. |

## Attacker model

### Local unprivileged process (same user)

- Can load `devicecheck.node` and mint DeviceCheck tokens for the app's bundle ID.
- Can read `~/Library/Application Support/Codex` and `~/.codex` (user-only permissions).
- Cannot read Keychain-encrypted cookie values without user keychain access.
- **Impact:** token minting is not a strong local isolation boundary; server-side Apple validation is the real check.

### Malicious proxy / MITM

- TLS validation applies; non-public roots are not explicitly checked by Sentinel-DC (unlike `umber-finch`).
- App uses Electron `net.fetch` / Chromium network stack.

### Modified app / injected code

- Sentinel-DC does **not** appear to check app signature, loaded modules, debugger presence, or hook libraries. It is narrower than `umber-finch` here.
- A modified client can still call `devicecheck.node` and produce a valid envelope; server-side attestation may or may not detect tampering depending on `/vs` and integrity-state logic.

### Replay

- DeviceCheck tokens are opaque and server-validated; replay window is controlled by Apple/OpenAI, not visible to client analysis.
- `X-OAI-IS` update uses compare-and-swap to prevent stale-response rollback.

## What Sentinel-DC protects against

- Requests from non-Apple-hardware or emulated environments that cannot produce a valid DeviceCheck token.
- Simple replay of stale integrity state (CAS check).
- Cross-account token attachment (expected-account check aborts with 409).

## What it does not protect against

- A local process calling the addon directly.
- A user with a valid device and account (token is legitimately generated).
- Content-level abuse inside a valid session.

## Open questions

- Does `/vs` add App Attest or other proof on top of DeviceCheck?
- How does the server score/retain integrity state?
- Are Windows builds using a different attestation mechanism not present in the macOS bundle?
