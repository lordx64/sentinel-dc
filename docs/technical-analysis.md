# Sentinel-DC — Technical Analysis

Analyzed build: `/Applications/ChatGPT.app` (Codex Desktop) `26.928.20755` (build `12246`), bundle `com.openai.codex`, team `2DC432GLL2`, on macOS arm64. Codex CLI bundled at `Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex`, version `0.159.0`.

All paths below are relative to `/Applications/ChatGPT.app/Contents/` unless noted. Extracted `app.asar` files are referenced by their archive path (e.g. `.vite/build/main-DPn4U9E8.js`).

## 1. Artifact inventory

| Artifact | Size (bytes) | SHA-256 | Notes |
| --- | ---: | --- | --- |
| `Resources/app.asar` | 538,253,308 | `2301fba40bd8fa237ccdb1369363e1deefaf27953da2d767d428225d5e9eedee` | Electron main/preload/worker/webview bundles. |
| `Resources/native/devicecheck.node` | 106,272 | `be8b763bd00fc286e32fa7b6ffe43cc13414bcfdb68285c5b35dd35d2a869bab` | DeviceCheck N-API addon. CDHash `bfe850acaae179ac2dbed1779f659864a4d4c2b7`. |
| `Resources/native/remote-control-device-key.node` | 139,616 | `fd00d53b87361e4b7a800546a0cb3c5c78a173c71c69e16e34868b580f56256e` | Secure Enclave / TPM device key for remote control. CDHash `7b7354863993a0f40567b0085953a93262c13678`. |
| `Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex` | 240,167,616 | `ccd1b9441d35ce30102059c78514a125d676e6765ea1d001033e8cbe88718314` | Rust CLI / app-server. CDHash `5e592aebd4810e72d96d9e3efc73abf7d1b9f89c`. |
| `Resources/native/sky.node` | — | `40d587578894159d617cca2af15db8e3d39c6ed8b6267a8a294da65a178a0f30` | Computer-use helper; not part of Sentinel-DC. |
| `Resources/native/remote-control-device-key.node` | 139,616 | `fd00d53b87361e4b7a800546a0cb3c5c78a173c71c69e16e34868b580f56256e` | Adjacent device-identity component. |
| `Info.plist` | 20,810 | `b1bc3d06c5a6109a3d2f8358a5877ecf2a89f49f258cf16d6151fbe47a7e7265` | `CFBundleShortVersionString=26.928.20755`, `CFBundleVersion=12246`. |
| `Resources/codex-cli/bin/codex-code-mode-host` | — | `cc02fea0bc65e50e0f8ed1eac3412521dd6d9be5d2d2e5e64b3200366758336e` | CLI helper. |

Extracted JS hashes (for diffing across versions):

| Extracted path | SHA-256 |
| --- | --- |
| `package.json` | `7d8510d010b05546aa5a62a47009295d7781356a35973de9ec58e7bcdbe5d062` |
| `.vite/build/main-DPn4U9E8.js` | `a4f5c2a3370c1b50f1a1c371fe2ebe6d196152e6c245be0dcdf04b02e7cac172` |
| `.vite/build/bootstrap-ClH9X4Aa.js` | `d152df26e2ec31fb745335b9684c577d1c592a65611fb45c2be4a37682284944` |
| `.vite/build/worker.js` | `99d12495c2a50e2a55b888ff0a5785563480614b345455ef56e1b100b5df7490` |
| `.vite/build/src-ghAWefM3.js` | `4ff55fed651b74a13b6cc7f65a47c6f662ffe5475b903cb902cffd545ad1252e` |
| `.vite/build/startup-requirements-Da3KfG8r.js` | `076910a884f85d9c61678914cb49ec10d9a2e478d283f74b15280190a2b56ad4` |
| `.vite/build/preload.js` | `a3e622f8d80a83e58fb3cfcc640fa7e14e6461cccdae9ef7d7b0c821dde256b7` |

Code signing:

- App: `codesign --verify --deep --strict` passes; `spctl` reports `accepted`, `source=Notarized Developer ID`, `origin=Developer ID Application: OpenAI OpCo, LLC (2DC432GLL2)`.
- App CDHash: `e1349d6ed2e68052b20be68e0a9fee08bd867ca117c167f9d9aa17e4bac293ec`.
- `devicecheck.node` is signed by the same team, hardened runtime, timestamp 2026-09-29 16:21:06.
- App entitlements include `com.apple.security.network.client`, `com.apple.security.cs.allow-jit`, `com.apple.security.cs.allow-unsigned-executable-memory`, keychain groups, and app groups. No explicit DeviceCheck entitlement appears in the app's entitlement plist or provisioning profile.

## 2. Native addon: `devicecheck.node`

- Format: Mach-O arm64 dylib, N-API module (`napi_register_module_v1`).
- Links: `DeviceCheck.framework`, `Foundation.framework`, `libc++`, `libSystem`, `libobjc`.
- Exports: `generateToken`, `isSupported`.
- Objective-C selectors visible in strings: `currentDevice`, `generateTokenWithCompletionHandler:`, `isSupported`, `base64EncodedStringWithOptions:`.
- Return object keys: `supported`, `tokenBase64`, `latencyMs`, `error`.
- Error paths: `timed out waiting for DeviceCheck token`, `DeviceCheck returned no token`.

Direct invocation from plain Node.js (no Electron, no app signature context):

```text
isSupported() -> true
generateToken() -> { supported: true, tokenBase64: <3004 chars>, latencyMs: ~20.6 }
raw token: 2251 bytes, hex prefix 02000000a4b9d0d882c6fa1a76caad7b
```

The token is opaque and device-specific. Do not commit real tokens. The addon does not enforce caller identity; the server validates the token with Apple using the supplied `bundle_id`.

## 3. Feature flag

In `.vite/build/main-DPn4U9E8.js`:

```js
function kr({platform:e=process.platform}={}){return e===`darwin`||e===`win32`}
function Ar({arch:e=process.arch,platform:t=process.platform}={}){return t===`darwin`&&e===`arm64`}
```

`deviceAttestation` defaults to `kr()` → `true` on macOS and Windows, `false` on Linux. It can be overridden in Dev builds via `CODEX_ELECTRON_DESKTOP_FEATURE_OVERRIDES`.

## 4. Attestation generation

The main process registers an internal app-server request handler:

```js
p.registerInternalServerRequestHandler({
  methods: [`attestation/generate`],
  handler: jr({ bundleIdentifier: m.wt(this.options.buildFlavor), getSignals: kb, resourcesPath: l })
})
```

`jr` only handles `attestation/generate`; `kr()` gates platform support.

### 4.1 Platform and architecture gates

`Mr()` implements the following order:

1. `!kr({platform})` → error envelope code `1`.
2. `platform !== "darwin"` → error envelope code `1` (Windows reaches this branch).
3. `!Ar({arch, platform})` → error envelope code `2` (Intel Mac).
4. `generateToken()` throws → error envelope code `4`.
5. `supported === false` → error envelope code `3`.
6. `supported === true` but `tokenBase64 == null` → error envelope code `4`.
7. Success → `{ token: "v1." + base64url(CBOR) }`.

`Nr()` (used by the cookie manager) returns `null` unless `darwin && arm64`, then calls `generateToken()` and returns `tokenBase64` if supported.

### 4.2 Signals

`kb()` reads the primary display and app locale:

```js
function kb(){
  let e=g.screen.getPrimaryDisplay();
  return Ab(m.Et, e.size.height, e.size.width, e.scaleFactor,
            g.app.getLocale(), g.app.getPreferredSystemLanguages(), Ob)
}
```

`Ab()` builds:

| Field | Source | Limit |
| --- | --- | --- |
| `schemaVersion` | constant `1` | — |
| `preferredLanguages` | `app.getPreferredSystemLanguages()` | max 16 entries, 64 chars each |
| `locale` | `app.getLocale()` | 64 chars |
| `timezone` | `Intl.DateTimeFormat().resolvedOptions().timeZone` | 64 chars |
| `screenSizeSum` | `Math.round(width + height)` of primary display | non-negative integer |
| `screenScale` | primary display `scaleFactor` | integer or float64 |
| `appSessionId` | `lY`, a random UUID generated at process start | 128 chars |

No window titles, file paths, usernames, hardware serials, or process lists are included in this envelope. The DeviceCheck token itself is opaque.

### 4.3 CBOR envelope

`Ir()` builds a CBOR map with `Buffer.from([160 + t.length])` (map header), then:

- `token` (text) **or** `error_code` (uint)
- `bundle_id` (text) — `com.openai.codex` for Prod, `com.openai.codex.beta` for PublicBeta, etc.
- `f` (text key) → nested map of 7 entries:
  - `0`: `schemaVersion` (uint)
  - `1`: `preferredLanguages` (array of text)
  - `2`: `locale` (text)
  - `3`: `timezone` (text)
  - `4`: `screenSizeSum` (uint)
  - `5`: `screenScale` (uint or float64)
  - `6`: `appSessionId` (text)
- `t` (text key) → `latencyMs` (float64) when present

Output format:

```text
v1.<base64url(CBOR map, no padding)>
```

The envelope is returned to the app-server as `{ token: "v1...." }`. The `token` field name is reused for both the success envelope and the error envelope.

### 4.4 Error codes

| Code | Meaning |
| ---: | --- |
| 1 | Platform unsupported (non-darwin, or platform outside darwin/win32) |
| 2 | macOS but not arm64 (Intel Mac) |
| 3 | DeviceCheck reported `supported: false` |
| 4 | Token generation threw, or returned no token |

## 5. DeviceCheck cookie manager (`Kge`)

Cookie name: `_devicecheck` on `.chatgpt.com` (observed domain `chatgpt.com` in the local Cookie DB).

Behavior:

- `ensureCookie(headers)`:
  - Reads `oai-did` from the request headers.
  - Reuses the cached cookie if `oai-did` is unchanged and the cookie is not within 60 seconds of expiry (`Gge = 60000`).
  - Otherwise calls `registerCookie(headers)`.
- `registerCookie(headers)`:
  - Calls `generateToken()`; throws `DeviceCheck token generation is unavailable` if null.
  - `POST https://chatgpt.com/backend-api/devicecheck` with JSON `{ "bundle_id": <bundle>, "device_token": <token> }`, `credentials: include`, and the request headers.
  - Requires HTTP 2xx; reads the `_devicecheck` cookie from the session; throws if missing.
- `attachToken(headers)`:
  - Calls `generateToken()` again.
  - Sets `x-sentinel-dc: {"token":"<token>"}`.
  - Removes any existing `oai-package-name` header (case-insensitive) and sets `OAI-Package-Name: <bundle>`.

The fetch wrapper only allows `attachToken` on:

- paths ending `/ios/attestation_challenge`
- `POST` paths matching `^/(?:backend-api|api)/messaging/rooms/[^/]+/messages$`

It refuses to attach the token to non-OpenAI URLs or without the desktop-surface flag.

## 6. Fetch wrapper and internal control headers

`Bue` / `performDesktopFetch` in `.vite/build/main-DPn4U9E8.js` reads control headers from the renderer and strips them before sending:

| Control header | Effect |
| --- | --- |
| `X-OpenAI-Attach-Auth` | Attach bearer token; validate expected account if `X-OpenAI-Expected-Account-Id` present. |
| `X-OpenAI-Attach-Desktop-Surface` | Add desktop-originator/surface headers and run `deviceCheckCookieManager.ensureCookie()`. |
| `X-OpenAI-Attach-DeviceCheck-Token` | Run `deviceCheckCookieManager.attachToken()` (adds `x-sentinel-dc` + `OAI-Package-Name`). |
| `X-OpenAI-Attach-Integrity-State` | Attach stored `X-OAI-IS` token if present; process `X-OAI-IS-Update` on response. |
| `X-OpenAI-Expected-Account-Id` | Abort with 409 `account_changed` if the token's account differs. |

The renderer (`webview/assets/app-shared-5d8e744d1fa1.js`) sets `X-OpenAI-Attach-Auth: 1` and `X-OpenAI-Attach-Integrity-State: 1` on its desktop fetch path. It sets `X-OpenAI-Attach-Desktop-Surface: 1` only when `window.electronBridge.isDeviceCheckSupported()` is true, which the preload defines as `process.platform === "darwin" && process.arch === "arm64"`.

`X-OpenAI-Attach-DeviceCheck-Token` is defined in the renderer constants (`qCt`) and checked in main (`r.ar(n)`), but the renderer only sets it on the specific attestation/messaging paths that need it.

## 7. Integrity state (`P_`)

Constants:

```js
var j_=`X-OAI-IS`, wue=`X-OAI-IS-Update`,
    Tue=/^ois1\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$/;
```

Rules:

- Valid token: non-empty string, ≤ 2048 chars, no leading/trailing whitespace, matches `ois1.<seg1>.<seg2>.<seg3>`.
- Stored in Electron global state under key `electron-integrity-state-envelope` (`s.O`).
- `getRequestState()` returns the stored token if valid.
- `storeResponseUpdate(responseHeaders, expectedState)` reads `X-OAI-IS-Update`; it replaces the stored value only if the new value is valid **and** the current stored value equals `expectedState` (compare-and-swap). This prevents a stale response from overwriting a newer state.
- `clear()` deletes the stored value.

The webview mirrors the state in a `__Secure-oai-is` cookie and reads delivery metadata headers `X-OAI-IS-Delivery-Attempt`, `-State`, `-Nonce`, `-Source`. The third `ois1` segment is a 16-char base64url nonce (`/^[A-Za-z0-9_-]{16}$/`).

## 8. Codex CLI attestation path

The Rust CLI binary contains:

- `app-server/src/attestation.rs`
- `attestation/generate` server request and `AttestationGenerateParams` / `AttestationGenerateResponse`
- `https://chatgpt.com/backend-api/vs`
- `x-oai-attestation` header on Responses API requests
- `requestAttestation` initialize capability
- errors: `failed to serialize app-server attestation envelope`, `attestation generation request failed`, `attestation generation request timed out`, `failed to deserialize attestation generation response`

The CLI asks the desktop app for an attestation envelope, then exchanges it at the `/vs` endpoint. The exact sub-route or request shape was not recoverable from strings alone; an authenticated `POST /backend-api/vs` with `{}` or `{"token":"invalid"}` returned 404 on the test account/build.

## 9. Adjacent device identity: `remote-control-device-key.node`

Not part of Sentinel-DC telemetry, but relevant to device identity:

- Exports `createDeviceKey`, `deleteDeviceKey`, `getDeviceKeyPublic`, `signDeviceKey`.
- Algorithms: `ecdsa_p256_sha256`, protection classes `hardware_secure_enclave`, `hardware_tpm`, `os_protected_nonextractable`.
- Keychain service pattern: `com.openai.codex.device-key.%@.%@`.
- Used for remote-control enrollment (`/codex/remote/control/client/enroll/start` etc.) and signed payload prefix `codex-device-key-sign-payload/v1`.
- On macOS the key is created in the Secure Enclave when available; errors include `hardware-backed device keys are not available on this platform`.

## 10. Other telemetry components

### 10.1 Sentry (crash/error reporting)

- DSN: `https://6719eaa18601933a26ac21499dcaba2f@o33249.ingest.us.sentry.io/4510999349821440`
- Release: `codex@<appVersion>`; environment: build flavor (`prod`); dist: build number.
- `tracesSampleRate: 0` in Sentry; tracing is handled separately by OTel.
- `beforeBreadcrumb`: truncates breadcrumb data over 2 KiB, caps at 20 keys, marks `codex_truncated_breadcrumb_data` / `codex_omitted_breadcrumb_data_keys`.
- `beforeSend`: attaches crashpad minidump sidecar metadata; in Prod, minidump attachment upload is sampled at 0.1% (`Math.random() < 0.001`); non-Prod always attaches.
- Integrations exclude `ChildProcess`, `Console`, `SentryMinidump`, `ElectronMinidump`; breadcrumbs restricted to `warn`/`error` levels.
- Tags: `sessionId`, `preRelease`, `minidumpAttachmentUploadEnabled`, `buildFlavor`, `bundle=electron`, `host=app`.
- User: `{ id: userId, authMethod, account_id }` from `set-telemetry-user`; worker receives `email` too via `worker-sentry-user-update`.
- Local files: `~/Library/Application Support/Codex/sentry/session.json`, `scope_v3.json`, `queue/queue-v2.json`.
- Observed local session: `release: codex@26.928.20755`, `environment: prod`, `did: user-…` (redacted), `userAgent: Node.js/24`.

### 10.2 Statsig (feature flags / dynamic configs)

Three client SDK keys are embedded:

| Key | Location | Observed use |
| --- | --- | --- |
| `client-2YS4VM2IdtjR2ryhC1yTotNzJqoYSn8OBOINHuBmjEm` | main bundle (`QWe`) | Desktop pre-auth transport; stable ID in `statsig-state.json`. |
| `client-sYWqzCYMRkUg4DqqiZcR5DGTNl2iD7zNJY0HoeDLzxR` | webview bundle | ChatGPT web client; logs go through `https://chatgpt.com/ces/v1/rgstr?k=…`. |
| `client-MkRuleRQBd6qakfnDYqJVR9JuXcY57Ljly3vi5JVUIO` | Codex CLI binary | CLI OTel metrics header. |

Endpoints:

- `https://ab.chatgpt.com/v1` (initialize)
- `https://api.oaistatsig.com/v1` (register events)
- `https://statsigcdn.openai.com/v1` (config specs)
- `https://statsigapi.net/v1/sdk_exception` (fallback exception URL)
- `https://chatgpt.com/ces/v1/rgstr?k=…` (web proxied register)

Local state: `~/Library/Application Support/Codex/statsig-state.json` contains `statsig-stable-id`.

Probe results: `POST https://ab.chatgpt.com/v1/initialize` with each key returned HTTP 200 with live gate/config payloads (6 gates/2 configs for desktop key; 184/454 for CLI key; 1,351/2,955 for web key). These are client SDK keys, not secrets.

### 10.3 OpenTelemetry metrics

- Endpoint: `https://ab.chatgpt.com/otlp/v1/metrics`
- Header: `statsig-api-key: client-MkRuleRQBd6qakfnDYqJVR9JuXcY57Ljly3vi5JVUIO`
- Probe: `POST` with `{}` returned HTTP 202 `{"success":true}`.
- Desktop traces: `exportTraceBatch()` posts to `m.U(options, "/o11y/v1/traces")` = `https://chatgpt.com/backend-api/o11y/v1/traces`, with auth and desktop originator, only when `otel.trace_exporter !== "none"`. `CODEX_OTEL_TRACES_ENDPOINT` override must be loopback.
- CLI config: `[otel]` table with `environment`, `exporter`, `trace_exporter`, `metrics_exporter`, `span_attributes`, `tracestate`, `log_user_prompt`, `log_agent_responses`, `log_guardian_assessments`, TLS config.

### 10.4 CES / Datadog-style log intake

- Endpoint: `https://chat.openai.com/ces/v1/telemetry/intake`
- Query: `ddforward=/api/v2/logs?ddsource=browser&dd-api-key=dummy-token&dd-evp-origin=browser&dd-request-id=<uuid>`
- Record fields: `message`, `status`, `source`, `service`, `env`, `date`, `logger.name`, `codex.app_session_id`, `platform`, `usr` (user info), `build_number`, `version`, `app_version`.
- Batching: 5 s interval, 50 records, 64 KiB; retries up to 5 with backoff; disabled when `analytics.enabled === false`.
- Disabled for worker telemetry when analytics is off; main RPC handler returns 204.

### 10.5 Codex CLI analytics events

- Endpoint: `/codex/analytics-events/events` (relative; base is `https://chatgpt.com/backend-api`).
- Config: `[analytics] enabled = false` in `config.toml`; `--analytics-default-enabled` flag for app-server (desktop launches app-server with this flag).
- Event methods observed in symbols: `track_request`, `track_app_used`, `track_plugin_used`, `track_notification`, `track_collab_tool_call`, `track_guardian_v2_event`, `track_plugin_measurements`, `track_guardian_session_event`, `accepted_line_fingerprint_event_requests`.
- Probe: unauthenticated `POST` → 401; authenticated `POST {}` → 400 with validation error `events` field required.

### 10.6 Datadog/CES log sink

- Endpoint: `https://chat.openai.com/ces/v1/telemetry/intake` (main/worker) and `https://chatgpt.com/ces/v1/telemetry/intake` (webview).
- `dd-api-key: dummy-token` (not a real Datadog key; CES proxy).
- `dd-evp-origin: browser`, `ddsource: browser`, `dd-request-id`.
- Log record: `{ message, status, source, service, env, date, logger:{name}, "codex.app_session_id", platform, usr, build_number, version, app_version }`.
- `usr` is `{ id, authMethod }` when signed in.
- Probe: `POST` dummy `[]` → HTTP 500 `{"ok":false,"error":"invalid telemetry payload"}`.

### 10.7 Local logs

- Desktop file logs: `~/Library/Logs/com.openai.codex/YYYY/MM/DD/codex-desktop-<session>-<pid>-t<thread>-i<instance>-<HHMMSS>-0.log`
- CLI SQLite log DB: `~/.codex/logs_2.sqlite` (table `logs`).
- Log lines include request header names when a request fails, e.g. `requestHeaderNames=["OAI-Language","X-OpenAI-Attach-Auth","X-OpenAI-Attach-Desktop-Surface","X-OpenAI-Attach-Integrity-State",…]`.

## 11. Local artifacts (redacted)

Observed on the test machine:

- `~/Library/Application Support/Codex/Default/Cookies`: `_devicecheck` (created 2026-12-30 11:37:29 UTC, expires 2026-12-31 11:37:29 UTC, 147-byte encrypted value), plus `oai-sc`, `_puid`, Cloudflare cookies.
- `~/Library/Application Support/Codex/sentry/session.json`: active Sentry session for `codex@26.928.20755`.
- `~/Library/Application Support/Codex/sentry/scope_v3.json`: user id, auth method, account id, tags, 200 breadcrumbs (some contain Statsig URLs with SDK keys).
- `~/Library/Application Support/Codex/statsig-state.json`: `statsig-stable-id`.
- `~/.codex/installation_id`: 36-char UUID.
- `~/.codex/auth.json`: `auth_mode`, `tokens.{id_token,access_token,refresh_token,account_id}`, `last_refresh`.
- `~/.codex/.codex-global-state.json`: desktop state; includes `electron-local-remote-control-installation-id`, `electron-desktop-otraces-sample-rate`, window bounds, project paths.
- `~/.codex/config.toml`: no `[analytics]` or `[otel]` section on the test machine (defaults apply).
- Running main process had `devicecheck.node` mapped; `lsof` showed one established HTTPS connection to a Cloudflare IP.

## 12. Reproduction pointers

- `scripts/verify.sh` checks hashes, signatures, and key strings.
- `scripts/probe.sh` reproduces the server probes with dummy values.
- `evidence/server-probes.md` records exact observed responses.
- `evidence/devicecheck-addon.md` records the direct addon invocation.
