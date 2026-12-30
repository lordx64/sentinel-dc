# Sentinel-DC vs Anthropic `umber-finch`

| Dimension | `umber-finch` (Claude Desktop) | Sentinel-DC (Codex Desktop) |
| --- | --- | --- |
| Core mechanism | Encrypted `umber-finch.bin` containing wasm VM | Apple DeviceCheck token + CBOR signal map + server integrity state |
| Local crypto | AES-256-GCM container keyed by server `grant` | Apple DeviceCheck (hardware-backed); no local container |
| Runtime | Custom wasm VM with native `ask` bridge | Plain JS in Electron main process + N-API addon |
| Queries | 153 native queries in offline run | No native query sweep; addon calls `DCDevice` only |
| Report size | 136 fields | 7 signal fields + token + bundle ID + latency |
| Detection breadth | Debugger, VM, hooks, TPM, Defender, hosts file, network, sessions, etc. | Locale/display/session signals + Apple attestation |
| Trigger | 1p login, remote gate, 24h throttle | `attestation/generate` RPC + desktop-surface requests; feature flag default on |
| Platform | Windows + macOS | macOS arm64 only for token; CLI cross-platform |
| Server validation | Grant/challenge/proof protocol | Apple DeviceCheck validation + opaque integrity state |
| Local persistence | Throttle table, safeStorage random value, App Attest key ID | `_devicecheck` cookie, `electron-integrity-state-envelope` |
| User control | No personal switch found | `[analytics] enabled = false` for analytics; no DeviceCheck-specific switch found |
| Evasiveness | High (encrypted wasm, anti-analysis checks) | Low (plain JS, readable strings, public keys) |
| Invasiveness | High (broad system/firmware/security inventory) | Low–medium (token + display/locale/session signals) |

## Bottom line

Both are anti-abuse device attestation. `umber-finch` tried to learn a lot about the machine; Sentinel-DC tries to prove the device is genuine with the least data possible. Sentinel-DC is less evasive and less invasive — but it is still device-level attestation tied to your account and install.
