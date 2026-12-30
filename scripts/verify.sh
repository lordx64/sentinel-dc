#!/usr/bin/env bash
set -euo pipefail
APP="/Applications/ChatGPT.app/Contents"
echo "== version =="
defaults read /Applications/ChatGPT.app/Contents/Info.plist CFBundleShortVersionString
defaults read /Applications/ChatGPT.app/Contents/Info.plist CFBundleVersion
echo "== hashes =="
shasum -a 256 \
  "$APP/Resources/app.asar" \
  "$APP/Resources/native/devicecheck.node" \
  "$APP/Resources/native/remote-control-device-key.node" \
  "$APP/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex" \
  "$APP/Info.plist"
echo "== signature =="
codesign --verify --deep --strict /Applications/ChatGPT.app && echo "codesign OK"
spctl -a -vv /Applications/ChatGPT.app 2>&1 | head -3
echo "== addon strings =="
strings -a "$APP/Resources/native/devicecheck.node" | grep -E 'generateToken|isSupported|DeviceCheck|timed out' | sort -u
echo "== CLI strings =="
strings -a "$APP/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex" | grep -E 'backend-api/vs|x-oai-attestation|attestation/generate' | head -5
echo "== local cookie =="
sqlite3 "$HOME/Library/Application Support/Codex/Default/Cookies" \
  "select host_key,name,datetime(creation_utc/1000000-11644473600,'unixepoch') created,datetime(expires_utc/1000000-11644473600,'unixepoch') expires from cookies where name='_devicecheck';" 2>/dev/null || true
