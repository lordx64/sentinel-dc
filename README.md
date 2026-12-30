<p align="center">
  <img src="docs/images/sentinel-dc-logo-512.png" alt="Sentinel-DC logo" width="220">
</p>

<h1 align="center">Sentinel-DC</h1>

<p align="center"><strong>Reverse engineering and privacy analysis of OpenAI Codex desktop device attestation, integrity state, and telemetry.</strong></p>

<p align="center">
  <a href="https://github.com/lordx64/sentinel-dc"><img alt="Repo" src="https://img.shields.io/badge/repo-private-111827?style=for-the-badge&logo=github"></a>
  <a href="docs/technical-analysis.md"><img alt="Analysis" src="https://img.shields.io/badge/analysis-full-22d3ee?style=for-the-badge"></a>
  <a href="docs/platform-matrix.md"><img alt="Platforms" src="https://img.shields.io/badge/platforms-macOS%20arm64%20%C2%B7%20Win%20%C2%B7%20Linux-818cf8?style=for-the-badge"></a>
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/badge/license-AGPL--3.0%20%2B%20addendum-f59e0b?style=for-the-badge"></a>
</p>

<p align="center">
  <img alt="Codex Desktop" src="https://img.shields.io/badge/Codex%20Desktop-26.928.20755-0ea5e9?style=flat-square">
  <img alt="Codex CLI" src="https://img.shields.io/badge/Codex%20CLI-0.159.0-0ea5e9?style=flat-square">
  <img alt="Bundle" src="https://img.shields.io/badge/bundle-com.openai.codex-0ea5e9?style=flat-square">
  <img alt="Team" src="https://img.shields.io/badge/team-2DC432GLL2-0ea5e9?style=flat-square">
  <img alt="Status" src="https://img.shields.io/badge/status-verified-22c55e?style=flat-square">
</p>

> Private investigation notebook. Built from the official macOS build installed on the author's machine, plus static analysis of the bundled Codex CLI. No OpenAI server code, no account data, no secrets are included in this repository.

---

## ⚡ TL;DR

The Codex desktop app (`/Applications/ChatGPT.app`, `com.openai.codex`, `26.928.20755`) ships a device-attestation stack that is the closest analogue to Anthropic's `umber-finch`:

| Component | Role |
| --- | --- |
| `Contents/Resources/native/devicecheck.node` | Native N-API addon that calls Apple's `DCDevice.currentDevice.generateTokenWithCompletionHandler:` and returns a DeviceCheck token. |
| `devicecheck-attestation` module in `app.asar` | Handles `attestation/generate`, wraps the token + device signals into a CBOR envelope prefixed `v1.`, and logs the result. |
| `DeviceCheckCookieManager` (`Kge`) | Registers the token at `POST https://chatgpt.com/backend-api/devicecheck`, stores the `_devicecheck` cookie, attaches `x-sentinel-dc` + `OAI-Package-Name` to selected requests. |
| Integrity state store (`P_`) | Stores a server-issued `ois1.<a>.<b>.<c>` token, sends it as `X-OAI-IS`, updates it from `X-OAI-IS-Update` with compare-and-swap. |
| `Bue` fetch wrapper | Internal `X-OpenAI-Attach-*` control headers decide whether auth, desktop surface, DeviceCheck token, and integrity state are attached. |
| Codex CLI `app-server/src/attestation.rs` | Requests `attestation/generate` from the desktop app, exchanges it at `https://chatgpt.com/backend-api/vs`, sends `x-oai-attestation` on Responses API calls. |

**Platform reality:** DeviceCheck token generation is implemented only for **macOS on Apple Silicon (`darwin` + `arm64`)**. Intel Mac → error `2`; Windows/Linux → error `1`; Linux feature flag is off by default.

**What leaves the machine:** a DeviceCheck token, a small signal map (locale, languages, timezone, screen size/scale, app session UUID), bundle ID, a server-issued integrity state token, and — through separate channels — Sentry crash/error events, Statsig evaluations, OTel metrics/traces, CES/Datadog logs, and CLI analytics events.

**What is not there:** no encrypted `.bin`/wasm VM like `umber-finch.bin`, no 153 native queries, no 136-field report, no debugger/VM/hook detection.

---

## 🧭 Table of contents

- [Artifact under analysis](#-artifact-under-analysis)
- [Architecture](#-architecture)
- [What is Sentinel-DC?](#-what-is-sentinel-dc)
- [60-second verification](#-60-second-verification)
- [Key findings](#-key-findings)
- [Who is this for?](#-who-is-this-for)
- [Documents](#-documents)
- [FAQ](#-faq)
- [Scope and limits](#-scope-and-limits)
- [What can be done with these findings](#-what-can-be-done-with-these-findings)
- [Responsible disclosure / safety](#-responsible-disclosure--safety)
- [License](#-license)

---

## 🔬 Artifact under analysis

| Item | Value |
| --- | --- |
| App | `/Applications/ChatGPT.app` (Codex Desktop) |
| Bundle ID | `com.openai.codex` |
| Version / build | `26.928.20755` / `12246` |
| Team ID | `2DC432GLL2` (OpenAI OpCo, LLC) |
| Signing | Developer ID Application, notarized, hardened runtime |
| Electron | `42.3.0` |
| Chromium | `154.0.8037.57` |
| Codex CLI | `0.159.0`, target `aarch64-apple-darwin` |
| `app.asar` | 538,253,308 bytes · SHA-256 `2301fba4…9eedee` |
| `devicecheck.node` | 106,272 bytes · SHA-256 `be8b763b…869bab` |
| `codex` CLI binary | 240,167,616 bytes · SHA-256 `ccd1b944…718314` |

Full hashes: [`evidence/hashes.txt`](evidence/hashes.txt) · reproduction: [`docs/verification.md`](docs/verification.md).

---

## 🏗 Architecture

<p align="center">
  <img src="docs/images/architecture.svg" alt="Sentinel-DC architecture diagram" width="920">
</p>

```text
Codex CLI app-server
  └─ server request: attestation/generate
       └─ Electron main process (devicecheck-attestation)
            ├─ devicecheck.node → Apple DeviceCheck → token (opaque, ~2.2 KB)
            ├─ signals: schemaVersion, preferredLanguages, locale, timezone,
            │           screenSizeSum, screenScale, appSessionId
            └─ CBOR map → "v1." + base64url
  └─ POST https://chatgpt.com/backend-api/vs
       └─ returns attestation token → attached as x-oai-attestation

Desktop renderer requests (OpenAI domains)
  ├─ X-OpenAI-Attach-Desktop-Surface → ensure `_devicecheck` cookie
  │    └─ POST https://chatgpt.com/backend-api/devicecheck {bundle_id, device_token}
  ├─ X-OpenAI-Attach-DeviceCheck-Token → add `x-sentinel-dc: {"token":"..."}`
  │    └─ only for `/ios/attestation_challenge` or messaging-room POSTs
  └─ X-OpenAI-Attach-Integrity-State → add `X-OAI-IS: ois1.x.y.z`
       └─ response `X-OAI-IS-Update` replaces it if it matches the expected state
```

---

## 🎯 What is Sentinel-DC?

Sentinel-DC is the name used in this report for the combined **DeviceCheck attestation + integrity-state** system. The code itself uses:

- logger/module name: `devicecheck-attestation`
- header prefix: `x-sentinel-dc` (and `x-sentinel-mairix-update-finished` in the webview bundle)
- RPC method: `attestation/generate`
- integrity headers: `X-OAI-IS`, `X-OAI-IS-Update`, `X-OAI-IS-Delivery-*`
- internal control headers: `X-OpenAI-Attach-Auth`, `X-OpenAI-Attach-Desktop-Surface`, `X-OpenAI-Attach-DeviceCheck-Token`, `X-OpenAI-Attach-Integrity-State`, `X-OpenAI-Expected-Account-Id`

---

## ⚡ 60-second verification

```bash
git clone https://github.com/lordx64/sentinel-dc.git
cd sentinel-dc
./scripts/verify.sh     # hashes, signatures, addon strings, local cookie
./scripts/probe.sh      # safe server probes with dummy values
```

Or manually:

```bash
shasum -a 256 /Applications/ChatGPT.app/Contents/Resources/app.asar
# 2301fba40bd8fa237ccdb1369363e1deefaf27953da2d767d428225d5e9eedee

node -e 'const m=require("/Applications/ChatGPT.app/Contents/Resources/native/devicecheck.node");
console.log(m.isSupported(), Object.keys(m))'
# true [ 'generateToken', 'isSupported' ]
```

---

## 🔎 Key findings

1. **DeviceCheck is real and active on this Mac.** `devicecheck.node` is mapped into the running main process; the `_devicecheck` cookie exists in `~/Library/Application Support/Codex/Default/Cookies` and was created at app startup on 2026-12-30.
2. **The native addon is callable from any local process.** Loading `devicecheck.node` in plain Node.js returns `isSupported() === true` and `generateToken()` returns a valid-looking 3,004-character base64 token (2,251 raw bytes, prefix `02000000…`) in ~20 ms. The addon does not check the caller's code signature.
3. **The server validates the token.** Authenticated `POST /backend-api/devicecheck` with a dummy token returns HTTP 400 `{"error":"Failed to validate device check for iOS"}`. Server-side Apple validation, not local trust.
4. **`x-oai-attestation` is separate from DeviceCheck.** The CLI binary contains `https://chatgpt.com/backend-api/vs`, `attestation/generate`, and `x-oai-attestation`. On the test account/build, `POST /backend-api/vs` returned 404; the exact sub-route or account gating is not yet confirmed.
5. **Public client keys are embedded and usable.** Sentry DSN, three Statsig client SDK keys, and the OTLP endpoint were extracted. Statsig keys return live gate/config payloads; OTLP accepts a dummy POST with the CLI key and returns `202 {"success":true}`.
6. **Integrity state is a server-issued opaque token.** Format `ois1.<seg1>.<seg2>.<seg3>`, max 2048 chars, third segment is a 16-char base64url nonce. Stored under `electron-integrity-state-envelope`; mirrored to the webview as `__Secure-oai-is`.
7. **Other telemetry exists independently of Sentinel-DC.** Sentry, Statsig, OpenTelemetry, CES/Datadog log intake, and Codex CLI analytics events. See [`docs/privacy-impact.md`](docs/privacy-impact.md).

---

## 🚀 60-second verification

```bash
# 1. Hashes
cd /Applications/ChatGPT.app/Contents
shasum -a 256 Resources/app.asar Resources/native/devicecheck.node \
  Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex

# 2. Signatures
codesign --verify --deep --strict /Applications/ChatGPT.app
spctl -a -vv /Applications/ChatGPT.app

# 3. Addon
node -e 'const m=require("/Applications/ChatGPT.app/Contents/Resources/native/devicecheck.node");
console.log(m.isSupported()); m.generateToken().then(r=>console.log(r.supported,r.tokenBase64.length))'

# 4. Local cookie
sqlite3 "$HOME/Library/Application Support/Codex/Default/Cookies" \
  "select host_key,name,datetime(creation_utc/1000000-11644473600,'unixepoch')
   from cookies where name='_devicecheck';"
```

Expected: hashes match `evidence/hashes.txt`; `isSupported()` true; token length ~3004; `_devicecheck` row for `chatgpt.com`.

---

## 🧠 Key findings

| # | Finding | Evidence |
| ---: | --- | --- |
| 1 | DeviceCheck token is generated by a native addon and wrapped in CBOR `v1.<base64url>` | [`evidence/devicecheck-addon.md`](evidence/devicecheck-addon.md) |
| 2 | Envelope contains bundle ID + 7 signals + latency | [`docs/technical-analysis.md`](docs/technical-analysis.md#43-cbor-envelope) |
| 3 | Token is registered via `POST /backend-api/devicecheck` and stored in `_devicecheck` cookie | [`docs/technical-analysis.md`](docs/technical-analysis.md#5-devicecheck-cookie-manager-kge) |
| 4 | Integrity state uses `X-OAI-IS` / `X-OAI-IS-Update` with CAS semantics | [`docs/technical-analysis.md`](docs/technical-analysis.md#7-integrity-state-p_) |
| 5 | CLI exchanges attestation at `/backend-api/vs` and sends `x-oai-attestation` | [`docs/technical-analysis.md`](docs/technical-analysis.md#8-codex-cli-attestation-path) |
| 6 | Separate telemetry: Sentry, Statsig, OTLP, CES/Datadog, CLI analytics | [`docs/technical-analysis.md`](docs/technical-analysis.md#10-other-telemetry-components) |
| 7 | `[analytics] enabled = false` disables analytics-gated channels | [`docs/privacy-impact.md`](docs/privacy-impact.md#7-regular-user-guidance) |
| 8 | Public client keys work: Statsig returns gates/configs, OTLP returns 202 | [`evidence/server-probes.md`](evidence/server-probes.md) |

---

## 👥 Who is this for?

| Audience | Start here |
| --- | --- |
| 🛡️ Security / RE | [`docs/technical-analysis.md`](docs/technical-analysis.md) · [`evidence/devicecheck-addon.md`](evidence/devicecheck-addon.md) |
| ⚖️ Trust & safety / legal | [`docs/privacy-impact.md`](docs/privacy-impact.md) · [`docs/threat-model.md`](docs/threat-model.md) |
| 🧑‍💻 Engineers | [`docs/quickstart.md`](docs/quickstart.md) · [`docs/verification.md`](docs/verification.md) |
| 👤 Regular users | [`docs/for-everyone.md`](docs/for-everyone.md) · [`docs/faq.md`](docs/faq.md) |
| 📣 Press / writers | [`docs/press-kit.md`](docs/press-kit.md) · [`docs/comparison.md`](docs/comparison.md) |

---

## 📚 Documents

| Document | Audience | Contents |
| --- | --- | --- |
| [`docs/technical-analysis.md`](docs/technical-analysis.md) | Security / RE | Every component, code path, CBOR layout, headers, endpoints, error codes, hashes. |
| [`docs/privacy-impact.md`](docs/privacy-impact.md) | Trust & safety, legal, users | What is exfiltrated, how, where, retention unknowns, user controls, comparison to `umber-finch`. |
| [`docs/platform-matrix.md`](docs/platform-matrix.md) | All | macOS arm64/x64, Windows, Linux behavior. |
| [`docs/verification.md`](docs/verification.md) | All | Step-by-step commands to confirm every finding. |
| [`docs/threat-model.md`](docs/threat-model.md) | Security | Trust boundaries, attacker model, what Sentinel-DC does and does not protect. |
| [`docs/for-everyone.md`](docs/for-everyone.md) | Regular users | Plain-English explainer, no jargon. |
| [`docs/press-kit.md`](docs/press-kit.md) | Writers | One-liners, key facts, quotes, numbers. |
| [`docs/comparison.md`](docs/comparison.md) | All | Side-by-side with Anthropic `umber-finch`. |
| [`docs/faq.md`](docs/faq.md) | All | Short answers to common questions. |
| [`docs/glossary.md`](docs/glossary.md) | All | DeviceCheck, CBOR, integrity state, etc. |
| [`docs/methodology.md`](docs/methodology.md) | Researchers | How the analysis was done and how to reproduce it. |
| [`docs/limitations.md`](docs/limitations.md) | All | What we could not confirm. |
| [`docs/roadmap.md`](docs/roadmap.md) | Contributors | What to investigate next. |
| [`docs/ethics.md`](docs/ethics.md) | All | Disclosure and safety boundaries. |
| [`CHANGELOG.md`](CHANGELOG.md) | All | Versioned findings. |

Evidence: [`evidence/hashes.txt`](evidence/hashes.txt) · [`evidence/server-probes.md`](evidence/server-probes.md) · [`evidence/local-observations.md`](evidence/local-observations.md) · [`evidence/devicecheck-addon.md`](evidence/devicecheck-addon.md).

---

## ❓ FAQ (short)

**Is this like `umber-finch`?** Same category — device attestation tied to account/install — but much narrower. No encrypted wasm VM, no native query sweep, no 136-field report.

**Does it read my chats?** Not in the Sentinel-DC envelope. Separate channels (Sentry minidumps, OTel `log_user_prompt`/`log_agent_responses`, CES logs) can incidentally capture content; see [`docs/privacy-impact.md`](docs/privacy-impact.md).

**Can I turn it off?** `[analytics] enabled = false` in `~/.codex/config.toml` disables analytics-gated channels (Sentry init, CES, worker analytics). No dedicated DeviceCheck toggle was found.

**Does it work on Windows/Linux?** DeviceCheck token generation does not. The feature flag is true on Windows but the handler returns error code `1`; Linux defaults off.

**Can I forge a token?** The addon will mint tokens for any local caller, but the server validates with Apple. A local token is not a bypass.

**Why is it called Sentinel-DC?** `x-sentinel-dc` is the header the app sends; `DC` = DeviceCheck.

More: [`docs/faq.md`](docs/faq.md).

---

## 🗂 Documents

| Document | Audience | Contents |
| --- | --- | --- |
| [`docs/technical-analysis.md`](docs/technical-analysis.md) | Security / RE | Full component-by-component RE. |
| [`docs/privacy-impact.md`](docs/privacy-impact.md) | Trust & safety, legal, users | Data categories, legal notes, user controls. |
| [`docs/platform-matrix.md`](docs/platform-matrix.md) | All | Platform behavior matrix. |
| [`docs/verification.md`](docs/verification.md) | All | Reproducible checks. |
| [`docs/threat-model.md`](docs/threat-model.md) | Security | Trust boundaries and attacker model. |
| [`docs/for-everyone.md`](docs/for-everyone.md) | Users | Plain-English explainer. |
| [`docs/press-kit.md`](docs/press-kit.md) | Writers | One-liners, facts, quotes. |
| [`docs/comparison.md`](docs/comparison.md) | All | Sentinel-DC vs `umber-finch`. |
| [`docs/faq.md`](docs/faq.md) | All | Common questions. |
| [`docs/glossary.md`](docs/glossary.md) | All | Terms. |
| [`docs/methodology.md`](docs/methodology.md) | Researchers | Method and tooling. |
| [`docs/limitations.md`](docs/limitations.md) | All | Open questions. |
| [`docs/roadmap.md`](docs/roadmap.md) | Contributors | Next steps. |

---

## ❓ FAQ

<details>
<summary><strong>Is Sentinel-DC spyware?</strong></summary>

No. It is a device-attestation mechanism: an Apple DeviceCheck token plus a small set of display/locale/session signals. It does not read chat text, files, or screen contents. The broader telemetry stack (Sentry, Statsig, OTel, CES, CLI analytics) is worth reviewing separately.
</details>

<details>
<summary><strong>How is it different from Anthropic's umber-finch?</strong></summary>

`umber-finch` was an encrypted wasm VM that ran 153 native queries and built a 136-field report (debugger, VM, hooks, TPM, Defender, hosts file, etc.). Sentinel-DC is plain JS + one native addon + Apple DeviceCheck + an opaque server-issued integrity token. See [`docs/comparison.md`](docs/comparison.md).
</details>

<details>
<summary><strong>Does it work on Intel Macs?</strong></summary>

No. `Ar()` requires `darwin && arm64`; Intel Macs get error code `2`. The preload's `isDeviceCheckSupported()` also returns false on x64.
</details>

<details>
<summary><strong>What is `ois1.…`?</strong></summary>

An opaque server-issued integrity-state token. The client only validates its shape (`ois1.<seg1>.<seg2>.<seg3>`, ≤2048 chars) and stores/rotates it. Its contents are not client-readable.
</details>

<details>
<summary><strong>Can I see what is sent?</strong></summary>

Yes — run `scripts/probe.sh`, inspect `~/Library/Logs/com.openai.codex`, and use a proxy. Do not share `auth.json`, cookies, `scope_v3.json`, or `logs_2.sqlite` publicly.
</details>

---

## 🧪 Scope and limits

- Static analysis of the official macOS build `26.928.20755`.
- Live local observation on one macOS arm64 machine (redacted).
- Safe server probes with dummy values.
- Windows/Linux behavior derived from shared JS/CLI code; no Windows/Linux binaries executed.
- Server-side storage, retention, and risk scoring are not visible from the client.

See [`docs/limitations.md`](docs/limitations.md).

---

## 🛠 What can be done with these findings

- **Verify a build:** `scripts/verify.sh` checks hashes, signatures, addon strings, local cookie state.
- **Mint a DeviceCheck token locally:** `require("…/devicecheck.node").generateToken()` works from plain Node.js on Apple Silicon. The server still validates with Apple.
- **Query feature flags:** embedded Statsig client keys return live gate/config payloads. They are public client keys, not secrets.
- **Send test metrics:** OTLP endpoint accepts a dummy POST with the CLI Statsig key (`202`).
- **Inspect integrity state:** look for `electron-integrity-state-envelope` in Electron global state and `__Secure-oai-is` in the webview cookie jar after a response with `X-OAI-IS-Update`.
- **Diff versions:** extracted JS hashes in `evidence/hashes.txt` make changes easy to spot.

---

## 🛡 Responsible disclosure / safety

This repository documents mechanism and data categories. It does **not** provide a recipe to forge devices, bypass attestation, or evade anti-abuse checks. Client-side keys (Sentry DSN, Statsig SDK keys) are public identifiers by design; they are listed so defenders can verify what the client uses.

---

## 📄 License

Same license as the reference repository (`LiteLoaderCC`): AGPL-3.0 plus the No-Claude Addendum. See [`LICENSE`](LICENSE).
