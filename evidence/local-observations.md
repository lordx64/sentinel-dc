# Local observations (redacted)

Machine: macOS arm64. Date: 2026-12-30. User/account/device identifiers are redacted.

## Running processes

- Main app: `/Applications/ChatGPT.app/Contents/MacOS/ChatGPT` (pid 738 at observation time).
- `devicecheck.node` mapped into pid 738.
- Codex CLI app-server: `CodexCLI.app/Contents/MacOS/codex -c features.code_mode_host=true app-server --analytics-default-enabled …`
- Codex exec-server: `codex exec-server --remote https://codex-cloud-environments.chatgpt.com/api --environment-id ccarenv_…` (environment id redacted).

## Cookies (`~/Library/Application Support/Codex/Default/Cookies`)

| Host | Name | Created (UTC) | Expires (UTC) | Encrypted length |
| --- | --- | --- | --- | ---: |
| `chatgpt.com` | `_devicecheck` | 2026-12-30 11:37:29 | 2026-12-31 11:37:29 | 147 |
| `chatgpt.com` | `oai-sc` | 2026-07-23 23:34:07 | 2027-07-23 23:34:07 | 291 |
| `chatgpt.com` | `_puid` | 2026-12-28 17:37:56 | 2027-01-04 17:37:56 | 131 |
| `chatgpt.com` | `__cf_bm`, `_cfuvid`, `__cflb`, `__oailb` | various | short-lived | — |

The `_devicecheck` creation time matches app startup log `2026-12-30T11:37:28Z`.

## Sentry

`~/Library/Application Support/Codex/sentry/session.json`:

```json
{"sid":"<redacted>","init":false,"timestamp":…,"started":…,"duration":…,"status":"ok","errors":1,"ignoreDuration":false,"did":"user-<redacted>","userAgent":"Node.js/24","release":"codex@26.928.20755","environment":"prod"}
```

`scope_v3.json` top-level keys: `scope`, `event`. Scope contains `user` (`id`, `authMethod`, `account_id`), `tags` (`sessionId`, `preRelease`, `minidumpAttachmentUploadEnabled`, `buildFlavor`, `bundle`, `host`), 200 breadcrumbs. Some breadcrumbs are Statsig console errors containing full URLs and SDK keys.

`queue/queue-v2.json` was `[]` at observation time.

## Statsig

`~/Library/Application Support/Codex/statsig-state.json`:

```json
{"statsig-stable-id":"<uuid-redacted>"}
```

## Codex home

- `~/.codex/installation_id`: UUID (redacted).
- `~/.codex/auth.json`: `auth_mode`, `tokens.{id_token,access_token,refresh_token,account_id}`, `last_refresh` (values redacted).
- `~/.codex/config.toml`: no `[analytics]` or `[otel]` section; defaults apply.
- `~/.codex/logs_2.sqlite`: 3,000 rows at observation; table `logs` has `ts`, `level`, `target`, `feedback_log_body`, `module_path`, `file`, `line`, `thread_id`, `process_uuid`.
- `~/.codex/.codex-global-state.json`: 36 keys; includes `electron-local-remote-control-installation-id`, `electron-desktop-otraces-sample-rate`, window bounds, project paths. No `electron-integrity-state-envelope` value present at observation time.

## Logs

`~/Library/Logs/com.openai.codex/2026/12/29/…` contains failed-request warnings with:

```text
attachAuth=true attachIntegrityState=true
requestHeaderNames=["OAI-Language","X-OpenAI-Attach-Auth","X-OpenAI-Attach-Desktop-Surface","X-OpenAI-Attach-Integrity-State","X-OpenAI-Expected-Account-Id","oai-did","x-oai-mcp-form-version","x-openai-codex-window-type","x-openai-web-frontend"]
```

No `DeviceCheck attestation generated` line was found in the inspected logs; the logger may be at a level not written to file or the event occurred without a log line.

## Network

`lsof -nP -i -a -p 738` showed one established HTTPS connection to a Cloudflare IP at observation time.

## Not observed on disk

- No `ois1.*` integrity state value found in `~/.codex/.codex-global-state.json`, `Preferences`, or Local Storage at observation time. The code stores it under `electron-integrity-state-envelope` in Electron global state; it may appear only after a server response supplies `X-OAI-IS-Update`.
- No `devicecheck`/`attestation` rows in `~/.codex/logs_2.sqlite` at observation time.
