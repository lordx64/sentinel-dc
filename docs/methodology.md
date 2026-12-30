# Methodology

1. **Inventory the installed app.** Read `Info.plist`, verify code signature/notarization, hash `app.asar`, native addons, and the bundled Codex CLI.
2. **Extract `app.asar`.** Use a minimal ASAR extractor; keep the extraction outside the repo.
3. **Locate telemetry strings.** Search for `devicecheck`, `sentinel`, `attestation`, `integrity`, `sentry`, `statsig`, `otlp`, `telemetry`, `analytics`, `X-OpenAI-Attach`.
4. **Read the minified bundles.** Use a small Node context printer around each match; record function names and exact header/endpoint strings.
5. **Inspect native addons.** `otool -L`, `nm -gU`, `strings`, `codesign -dvvv`, `codesign -d --entitlements`.
6. **Invoke the addon directly.** Load `devicecheck.node` in plain Node.js; call `isSupported()` and `generateToken()`; record shape/length/prefix only, never the token value.
7. **Inspect local state.** Cookies SQLite, Sentry scope/session, Statsig state, `~/.codex` config/auth/global state, logs. Redact all identifiers.
8. **Probe endpoints safely.** Unauthenticated and authenticated requests with dummy values; record status, headers, body; never store real tokens/cookies.
9. **Query public client keys.** Use embedded Statsig keys with a dummy user to confirm they return live configs; use the CLI key against OTLP with `{}` to confirm 202.
10. **Cross-check platform branches.** Read `kr()`, `Ar()`, `Mr()`, `Nr()`, preload `isDeviceCheckSupported`, and build-flavor bundle ID mapping.

Tools: macOS shell, `node`, `python3`, `sqlite3`, `curl`, `openssl`, `codesign`, `spctl`, `otool`, `nm`, `strings`, `shasum`.

Limitations: minified code, no source maps, no live proxy capture of a full attestation cycle in this pass.
