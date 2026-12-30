# FAQ

**Is Sentinel-DC spyware?**
No. It is a device-attestation mechanism: an Apple DeviceCheck token plus a small signal map. It does not read chat text, files, or screen contents.

**Why "Sentinel-DC"?**
The app sends `x-sentinel-dc`; `DC` = DeviceCheck.

**Is it the same as Anthropic's `umber-finch`?**
Same category, different design. `umber-finch` used an encrypted wasm VM and a 136-field report. Sentinel-DC uses Apple DeviceCheck + a 7-field signal map + an opaque integrity token. See [`comparison.md`](comparison.md).

**Does it run on Windows or Linux?**
The feature flag is true on Windows, but `attestation/generate` returns error code `1` because the handler requires `darwin`. Linux defaults off. DeviceCheck is an Apple framework.

**Does it run on Intel Macs?**
No. `Ar()` requires `darwin && arm64`; Intel gets error code `2`. The preload's `isDeviceCheckSupported()` returns false on x64, so the renderer does not request token attachment.

**What is the `_devicecheck` cookie?**
A server-set cookie on `chatgpt.com` created by `POST /backend-api/devicecheck` with `{bundle_id, device_token}`. It expires after 1 day and is refreshed when `oai-did` changes or within 60 seconds of expiry.

**What is `ois1.…`?**
An opaque server-issued integrity-state token. Format `ois1.<seg1>.<seg2>.<seg3>`, max 2048 chars. The third segment is a 16-char base64url nonce. Stored in Electron global state under `electron-integrity-state-envelope`.

**What is `x-oai-attestation`?**
A header the Codex CLI attaches to Responses API requests after exchanging an attestation envelope at `https://chatgpt.com/backend-api/vs`.

**Can I disable it?**
`[analytics] enabled = false` disables analytics-gated channels (Sentry init, CES, worker analytics). It is not confirmed to disable DeviceCheck registration/attestation. No DeviceCheck-specific toggle was found.

**Can I forge a token?**
The addon will generate tokens for any local caller, but the server validates with Apple. A dummy token returns HTTP 400 `Failed to validate device check for iOS`.

**Why did `/backend-api/vs` return 404?**
Unknown. The literal URL is in the CLI binary. It may be account-gated, build-gated, or require a sub-path/body not recovered from strings.

**Is my `auth.json` safe?**
It contains OAuth tokens. Never share it. Same for `scope_v3.json`, cookies, and `logs_2.sqlite`.

**Does `analytics.enabled = false` stop DeviceCheck?**
Not confirmed. It disables Sentry init, CES, and worker analytics in code. DeviceCheck feature flag is separate.

**Where are the hashes?**
[`evidence/hashes.txt`](evidence/hashes.txt).

**How do I verify?**
[`verification.md`](verification.md) or `./scripts/verify.sh`.
