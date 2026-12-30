# Platform Matrix

Derived from shared JavaScript in `app.asar` and the Codex CLI binary. Only macOS arm64 was executed live for this report.

| Platform | `deviceAttestation` flag default | `attestation/generate` result | DeviceCheck cookie registration | Notes |
| --- | --- | --- | --- | --- |
| macOS arm64 | `true` | Success: `v1.<CBOR>` with token | Yes, on desktop-surface requests | Full Sentinel-DC path. |
| macOS x64 (Intel) | `true` | Error code `2` (unsupported arch) | `generateToken()` returns null → `ensureCookie` would throw if desktop-surface header is set | Preload `isDeviceCheckSupported()` returns false on x64, so renderer does not set Desktop-Surface; token path effectively inactive. |
| Windows x64/arm64 | `true` | Error code `1` (platform !== darwin) | Same null-token caveat; renderer `isDeviceCheckSupported()` false | Feature flag true but no DeviceCheck token. Windows may use other attestation/identity mechanisms not covered here. |
| Linux | `false` | Error code `1` | Renderer `isDeviceCheckSupported()` false | Feature off by default. |
| Codex CLI (all platforms) | n/a | Requests `attestation/generate` from desktop app | n/a | CLI itself does not call DeviceCheck; it depends on the desktop handler. |

## Platform details

- `kr()` returns true for `darwin` and `win32`.
- `Ar()` returns true only for `darwin` + `arm64`.
- `Nr()` returns null unless `darwin` + `arm64`.
- `preload.js` exposes `isDeviceCheckSupported: () => process.platform === "darwin" && process.arch === "arm64"` and `isIntelMacBuild: () => process.platform === "darwin" && process.arch === "x64"`.
- On macOS x64, the app can detect Intel Mac builds (`isIntelMacBuild`) and the attestation handler returns error code 2.
- On Windows, `devicecheck.node` may not be shipped or may be a stub; the JS path returns error code 1 before loading the addon (`if(i!==darwin) return Fr(1,...)`), so the addon is not required for the error path.
- Linux: `kr()` false, so `jr` returns `Promise.resolve(Fr(1,...))` without loading the addon.

## Build flavors and bundle IDs

From `bootstrap-ClH9X4Aa.js` (`vY`):

| Flavor | Bundle ID |
| --- | --- |
| Prod | `com.openai.codex` |
| PublicBeta | `com.openai.codex.beta` |
| InternalAlpha | `com.openai.codex.alpha` |
| Nightly | `com.openai.codex.nightly` |
| Dev | `com.openai.codex.dev` |
| Agent | `com.openai.codex.agent` |

The bundle ID is included in the CBOR envelope and in `OAI-Package-Name`.
