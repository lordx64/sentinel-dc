# Sentinel-DC (DeviceCheck)

**Reverse engineering and privacy analysis of OpenAI Codex desktop device attestation, integrity state, and telemetry.**

> Private investigation notebook. Built from the official macOS build installed on the author's machine, plus static analysis of the bundled Codex CLI. No OpenAI server code, no account data, no secrets are included in this repository.

## TL;DR

The Codex desktop app (`/Applications/ChatGPT.app`, bundle `com.openai.codex`, version `26.928.20755`, build `12246`) ships a device-attestation stack that is the closest analogue to Anthropic's `umber-finch`:

| Component | Role |
| --- | --- |
| `Contents/Resources/native/devicecheck.node` | Native N-API addon that calls Apple's `DCDevice.currentDevice.generateTokenWithCompletionHandler:` and returns a DeviceCheck token. |
| `devicecheck-attestation` module in `app.asar` | Handles `attestation/generate`, wraps the DeviceCheck token plus device signals into a CBOR envelope prefixed `v1.`, and logs the result. |
| `DeviceCheckCookieManager` (`Kge`) | Registers the device token at `POST https://chatgpt.com/backend-api/devicecheck`, stores the `_devicecheck` cookie, and attaches `x-sentinel-dc` + `OAI-Package-Name` to selected requests. |
| Integrity state store (`P_`) | Stores a server-issued `ois1.<a>.<b>.<c>` token, sends it as `X-OAI-IS`, and updates it from `X-OAI-IS-Update` with compare-and-swap semantics. |
| `Bue` fetch wrapper | Internal renderer→main control headers (`X-OpenAI-Attach-*`) decide whether auth, desktop surface, DeviceCheck token, and integrity state are attached. |
| Codex CLI `app-server/src/attestation.rs` | Requests `attestation/generate` from the desktop app, exchanges it at `https://chatgpt.com/backend-api/vs`, and sends `x-oai-attestation` on Responses API calls. |

**Platform support:** DeviceCheck token generation is implemented only for **macOS on Apple Silicon (`darwin` + `arm64`)**. On macOS Intel it returns error code `2`; on Windows and Linux it returns error code `1`. The feature flag itself defaults to `true` on macOS and Windows, `false` on Linux.

**What leaves the machine:** a DeviceCheck token (opaque Apple-signed blob), a small signal map (locale, preferred languages, timezone, screen size sum, screen scale, app session UUID), the bundle ID, a server-issued integrity state token, and — through separate channels — Sentry crash/error events, Statsig feature-flag evaluations, OpenTelemetry metrics/traces, Datadog-style CES logs, and Codex CLI analytics events.

**What is not present:** no encrypted `.bin`/wasm VM like `umber-finch.bin`. The logic is plain JavaScript in `app.asar` plus one native addon and Apple's DeviceCheck service.

## Artifact under analysis

| Item | Value |
| --- | --- |
| App | `/Applications/ChatGPT.app` (Codex Desktop) |
| Bundle ID | `com.openai.codex` |
| Version / build | `26.928.20755` / `12246` |
| Team ID | `2DC432GLL2` (OpenAI OpCo, LLC) |
| Signing | Developer ID Application, notarized, hardened runtime |
| Electron | `42.3.0` (from `package.json`) |
| Chromium | `154.0.8037.57` |
| Codex CLI | `0.159.0`, target `aarch64-apple-darwin` |
| `app.asar` | 538,253,308 bytes, SHA-256 `2301fba40bd8fa237ccdb1369363e1deefaf27953da2d767d428225d5e9eedee` |
| `devicecheck.node` | 106,272 bytes, SHA-256 `be8b763bd00fc286e32fa7b6ffe43cc13414bcfdb68285c5b35dd35d2a869bab` |
| `codex` CLI binary | 240,167,616 bytes, SHA-256 `ccd1b9441d35ce30102059c78514a125d676e6765ea1d001033e8cbe88718314` |

Full hashes and reproduction commands: [`evidence/hashes.txt`](evidence/hashes.txt) and [`docs/verification.md`](docs/verification.md).

## What is Sentinel-DC?

Sentinel-DC is the name used in this report for the combined **DeviceCheck attestation + integrity-state** system. The code itself uses:

- logger/module name: `devicecheck-attestation`
- header prefix: `x-sentinel-dc` (and `x-sentinel-mairix-update-finished` in the webview bundle)
- RPC method: `attestation/generate`
- integrity headers: `X-OAI-IS`, `X-OAI-IS-Update`, `X-OAI-IS-Delivery-*`
- internal control headers: `X-OpenAI-Attach-Auth`, `X-OpenAI-Attach-Desktop-Surface`, `X-OpenAI-Attach-DeviceCheck-Token`, `X-OpenAI-Attach-Integrity-State`, `X-OpenAI-Expected-Account-Id`

## Data flow (macOS arm64)

```text
Codex CLI app-server
  └─ server request: attestation/generate
       └─ Electron main process (devicecheck-attestation)
            ├─ devicecheck.node → Apple DeviceCheck → token (opaque, ~2.2 KB)
            ├─ signals: schemaVersion, preferredLanguages, locale, timezone,
            │           screenSizeSum, screenScale, appSessionId
            └─ CBOR map → "v1." + base64url
  └─ POST https://chatgpt.com/backend-api/vs  (observed literal in CLI binary)
       └─ returns attestation token → attached as x-oai-attestation

Desktop renderer requests (OpenAI domains)
  ├─ X-OpenAI-Attach-Desktop-Surface → main process ensures `_devicecheck` cookie
  │    └─ POST https://chatgpt.com/backend-api/devicecheck {bundle_id, device_token}
  ├─ X-OpenAI-Attach-DeviceCheck-Token → main adds `x-sentinel-dc: {"token":"..."}`
  │    └─ only for `/ios/attestation_challenge` or messaging-room POSTs
  └─ X-OpenAI-Attach-Integrity-State → main adds `X-OAI-IS: ois1.x.y.z`
       └─ response `X-OAI-IS-Update` replaces it if it matches the expected state
```

## Documents

| Document | Audience | Contents |
| --- | --- | --- |
| [`docs/technical-analysis.md`](docs/technical-analysis.md) | Security / reverse engineers | Every component, code path, CBOR layout, headers, endpoints, error codes, hashes, offsets. |
| [`docs/privacy-impact.md`](docs/privacy-impact.md) | Trust & safety, legal, regular users | What is exfiltrated, how, where, why, retention unknowns, user controls, comparison to `umber-finch`. |
| [`docs/platform-matrix.md`](docs/platform-matrix.md) | All | macOS arm64/x64, Windows, Linux behavior and limitations. |
| [`docs/verification.md`](docs/verification.md) | Anyone | Step-by-step commands to confirm every finding on a clean machine. |
| [`evidence/hashes.txt`](evidence/hashes.txt) | All | SHA-256 and CDHash values of analyzed artifacts. |
| [`evidence/server-probes.md`](evidence/server-probes.md) | Security | Unauthenticated and authenticated probe results for every endpoint. |
| [`evidence/local-observations.md`](evidence/local-observations.md) | All | Redacted local artifacts observed on the test machine. |
| [`evidence/devicecheck-addon.md`](evidence/devicecheck-addon.md) | Security | Native addon exports, imports, strings, and direct invocation result. |
| [`scripts/verify.sh`](scripts/verify.sh) | All | Hash + string + signature verification script. |
| [`scripts/probe.sh`](scripts/probe.sh) | Security | Safe endpoint probes (no real tokens sent). |

## Key findings

1. **DeviceCheck is real and active on this Mac.** `devicecheck.node` is mapped into the running main process; the `_devicecheck` cookie exists in `~/Library/Application Support/Codex/Default/Cookies` and was created at app startup on 2026-12-30.
2. **The native addon is callable from any local process.** Loading `devicecheck.node` in plain Node.js returns `isSupported() === true` and `generateToken()` returns a valid-looking 3,004-character base64 token (2,251 raw bytes, prefix `02000000…`) in ~20 ms. The addon itself does not check the caller's code signature or entitlements.
3. **The server validates the token.** An authenticated `POST /backend-api/devicecheck` with a dummy token returns HTTP 400 `{"error":"Failed to validate device check for iOS"}`. This confirms server-side validation with Apple, not local trust.
4. **The `x-oai-attestation` path is separate from DeviceCheck.** The CLI binary contains `https://chatgpt.com/backend-api/vs`, `attestation/generate`, and `x-oai-attestation`. On the test account/build, `POST /backend-api/vs` returned 404; the exact sub-route or account gating is not yet confirmed.
5. **Public client keys are embedded and usable.** Sentry DSN, three Statsig client SDK keys, and the OTLP endpoint were extracted. The Statsig keys return live gate/config payloads; the OTLP endpoint accepts a dummy POST with the CLI Statsig key and returns `202 {"success":true}`.
6. **Integrity state is a server-issued opaque token.** Format `ois1.<seg1>.<seg2>.<seg3>`, max 2048 chars, third segment is a 16-char base64url nonce. It is stored in Electron global state under `electron-integrity-state-envelope` and mirrored to the webview as `__Secure-oai-is`.
7. **Other telemetry channels exist independently of Sentinel-DC.** Sentry, Statsig, OpenTelemetry metrics/traces, CES/Datadog log intake, and Codex CLI analytics events. See `docs/privacy-impact.md`.

## Scope and limits

- Static analysis of the official macOS build `26.928.20755` installed at `/Applications/ChatGPT.app`.
- Live local observation on one macOS arm64 machine (redacted).
- Safe server probes with dummy values; no account data, tokens, or cookies are stored here.
- Windows and Linux behavior is derived from the shared JavaScript/CLI code. No Windows or Linux binaries were executed for this report.
- Server-side storage, retention, and risk-scoring logic are not visible from the client.

## What can be done with these findings

- **Verify a build:** `scripts/verify.sh` checks hashes, signatures, addon strings, and local cookie state.
- **Mint a DeviceCheck token locally:** `require("…/devicecheck.node").generateToken()` works from plain Node.js on Apple Silicon. The server still validates the token with Apple, so a local token is not a bypass.
- **Query feature flags:** the embedded Statsig client keys return live gate/config payloads from `https://ab.chatgpt.com/v1/initialize`. They are public client keys, not secrets.
- **Send test metrics:** the OTLP endpoint accepts a dummy POST with the CLI Statsig key (`202 {"success":true}`).
- **Inspect integrity state:** look for `electron-integrity-state-envelope` in Electron global state and `__Secure-oai-is` in the webview cookie jar after a successful OpenAI response carrying `X-OAI-IS-Update`.
- **Diff versions:** the extracted JS hashes in `evidence/hashes.txt` make it easy to detect when OpenAI changes the envelope, signals, or endpoints.

## Responsible disclosure / safety

This repository documents mechanism and data categories. It does **not** provide a recipe to forge devices, bypass attestation, or evade anti-abuse checks. Client-side keys (Sentry DSN, Statsig SDK keys) are public identifiers by design; they are listed so defenders can verify what the client uses.

## License

Same license as the reference repository (`LiteLoaderCC`): AGPL-3.0 plus the No-Claude Addendum. See [`LICENSE`](LICENSE).
