# Quickstart

## Requirements

- macOS on Apple Silicon (for live DeviceCheck testing).
- `node`, `python3`, `sqlite3`, `curl`, `openssl`, Xcode command-line tools (`codesign`, `spctl`, `otool`, `nm`, `strings`).

## 1. Clone and verify

```bash
git clone https://github.com/lordx64/sentinel-dc.git
cd sentinel-dc
./scripts/verify.sh
```

## 2. Run safe probes

```bash
./scripts/probe.sh
```

This sends only dummy values. If `~/.codex/auth.json` exists it uses the local access token transiently for authenticated probes and does not print it.

## 3. Inspect the app yourself

```bash
# Extract app.asar (use any ASAR tool; reference repo has lab/tools/extract-asar.mjs)
node extract-asar.mjs /Applications/ChatGPT.app/Contents/Resources/app.asar /tmp/codex-asar

# Search key strings
grep -n 'devicecheck-attestation\|x-sentinel-dc\|X-OAI-IS\|attestation/generate' \
  /tmp/codex-asar/.vite/build/main-DPn4U9E8.js | head
```

## 4. Test the addon

```bash
node -e '
const m = require("/Applications/ChatGPT.app/Contents/Resources/native/devicecheck.node");
console.log("supported:", m.isSupported());
m.generateToken().then(r => {
  console.log("ok:", r.supported, "ms:", r.latencyMs, "b64:", r.tokenBase64?.length);
});
'
```

Do not paste the token anywhere public.

## 5. Inspect local state

```bash
sqlite3 "$HOME/Library/Application Support/Codex/Default/Cookies" \
  "select host_key,name,datetime(creation_utc/1000000-11644473600,'unixepoch')
   from cookies where name='_devicecheck';"
cat "$HOME/Library/Application Support/Codex/sentry/session.json"
cat "$HOME/Library/Application Support/Codex/statsig-state.json"
```

## 6. Read the deep dive

- [`technical-analysis.md`](technical-analysis.md)
- [`privacy-impact.md`](privacy-impact.md)
- [`platform-matrix.md`](platform-matrix.md)
- [`verification.md`](verification.md)
