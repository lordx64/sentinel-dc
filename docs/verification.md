# Verification Guide

Everything in this report can be checked against the official app bundle. Commands assume `/Applications/ChatGPT.app` and macOS.

## 1. Verify hashes

```bash
cd /Applications/ChatGPT.app/Contents
shasum -a 256 \
  Resources/app.asar \
  Resources/native/devicecheck.node \
  Resources/native/remote-control-device-key.node \
  Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex \
  Resources/codex-cli/bin/codex-code-mode-host \
  Info.plist
```

Expected values are in `evidence/hashes.txt`.

## 2. Verify signatures and notarization

```bash
codesign --verify --deep --strict --verbose=2 /Applications/ChatGPT.app
spctl -a -vv /Applications/ChatGPT.app
codesign -dvvv /Applications/ChatGPT.app 2>&1 | grep -E 'Identifier|TeamIdentifier|CDHash|Timestamp'
codesign -dvvv /Applications/ChatGPT.app/Contents/Resources/native/devicecheck.node 2>&1 | grep -E 'Identifier|TeamIdentifier|CDHash|Timestamp'
```

Expected: valid on disk, satisfies designated requirement, accepted/notarized, team `2DC432GLL2`.

## 3. Verify the addon

```bash
node -e '
const m = require("/Applications/ChatGPT.app/Contents/Resources/native/devicecheck.node");
console.log("exports", Object.keys(m));
console.log("isSupported", m.isSupported());
m.generateToken().then(r => {
  console.log("supported", r.supported, "latencyMs", r.latencyMs,
              "tokenLen", r.tokenBase64?.length,
              "rawLen", r.tokenBase64 ? Buffer.from(r.tokenBase64, "base64").length : null);
});
'
```

Expected on Apple Silicon: `exports [ 'generateToken', 'isSupported' ]`, `isSupported true`, `supported true`, token length ~3004 base64 chars / ~2251 raw bytes. Do not paste the token anywhere public.

## 4. Verify strings in the app bundle

```bash
APP=/Applications/ChatGPT.app/Contents/Resources
strings -a "$APP/native/devicecheck.node" | grep -E 'generateToken|isSupported|DeviceCheck|timed out'
strings -a "$APP/codex-cli/CodexCLI.app/Contents/MacOS/codex" | grep -E 'backend-api/vs|x-oai-attestation|attestation/generate'
```

## 5. Extract and inspect `app.asar`

Use any ASAR extractor. The reference repo's `lab/tools/extract-asar.mjs` works:

```bash
node extract-asar.mjs /Applications/ChatGPT.app/Contents/Resources/app.asar /tmp/codex-asar
grep -n 'devicecheck-attestation\|x-sentinel-dc\|X-OAI-IS\|attestation/generate' \
  /tmp/codex-asar/.vite/build/main-DPn4U9E8.js | head
```

Key strings to look for:

- `devicecheck-attestation`
- `devicecheck.node`
- `x-sentinel-dc`
- `X-OAI-IS`, `X-OAI-IS-Update`
- `X-OpenAI-Attach-Auth`, `X-OpenAI-Attach-Desktop-Surface`, `X-OpenAI-Attach-DeviceCheck-Token`, `X-OpenAI-Attach-Integrity-State`
- `ois1.`
- `https://chatgpt.com/backend-api/devicecheck`
- `https://ab.chatgpt.com/otlp/v1/metrics`
- `https://chat.openai.com/ces/v1/telemetry/intake`
- `https://chatgpt.com/backend-api/vs`
- Sentry DSN `6719eaa18601933a26ac21499dcaba2f@o33249.ingest.us.sentry.io/4510999349821440`
- Statsig keys `client-2YS4…`, `client-sYWq…`, `client-MkRule…`

## 6. Verify local state

```bash
sqlite3 "$HOME/Library/Application Support/Codex/Default/Cookies" \
  "select host_key,name,datetime(creation_utc/1000000-11644473600,'unixepoch') created,
          datetime(expires_utc/1000000-11644473600,'unixepoch') expires
   from cookies where name='_devicecheck';"
cat "$HOME/Library/Application Support/Codex/sentry/session.json"
cat "$HOME/Library/Application Support/Codex/statsig-state.json"
```

Expected: `_devicecheck` row for `chatgpt.com` or `.chatgpt.com`; Sentry session with `release: codex@<version>`; Statsig stable ID.

## 7. Verify the running process loads the addon

```bash
pgrep -fl 'ChatGPT.app/Contents/MacOS/ChatGPT'
lsof -p <pid> | grep devicecheck.node
```

Expected: `devicecheck.node` mapped as `txt` in the main process.

## 8. Verify the CBOR envelope format

The envelope is `v1.` + base64url(CBOR map). A minimal decoder:

```js
// after obtaining a token from the addon + signals, or from a live capture
const [ver, b64] = token.split(".");
const buf = Buffer.from(b64.replaceAll("-", "+").replaceAll("_", "/"), "base64");
console.log(ver, buf.length, buf.subarray(0, 16).toString("hex"));
```

Map keys are `token`/`error_code`, `bundle_id`, `f`, `t`. `f` is a 7-entry map keyed `0..6`.

## 9. Verify server behavior

Run `scripts/probe.sh`. It sends only dummy values and never prints your access token. Expected highlights:

- `POST /backend-api/devicecheck` unauthenticated → `401 {"detail":"Unauthorized"}`.
- `POST /backend-api/devicecheck` authenticated with dummy token → `400 {"error":"Failed to validate device check for iOS"}`.
- `POST /backend-api/codex/analytics-events/events` unauthenticated → `401`; authenticated `{}` → `400` validation error requiring `events`.
- `POST https://ab.chatgpt.com/otlp/v1/metrics` with CLI Statsig key and `{}` → `202 {"success":true}`.
- `POST https://ab.chatgpt.com/v1/initialize` with a client Statsig key → `200` with gates/configs.

## 10. Verify local logs

```bash
grep -iE 'devicecheck|attestation|sentinel|integrity' \
  "$HOME/Library/Logs/com.openai.codex"/2026/12/*/*.log | head
```

On the test machine this showed `attachIntegrityState=true` and header names including `X-OpenAI-Attach-Desktop-Surface` / `X-OpenAI-Attach-Integrity-State` in failed-request logs.

## 11. Verify code signing entitlements

```bash
codesign -d --entitlements :- /Applications/ChatGPT.app
security cms -D -i /Applications/ChatGPT.app/Contents/embedded.provisionprofile | plutil -p -
```

Note: no explicit DeviceCheck entitlement appears in the profile; the addon relies on the app's team/bundle identity and Apple's DeviceCheck framework.
