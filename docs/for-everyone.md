# Sentinel-DC for Everyone

**What is this?** A plain-English summary of what the Codex desktop app checks about your Mac and what it sends to OpenAI.

## The short version

OpenAI added a device check to the Codex app. It is called **Sentinel-DC** in this report. It asks Apple's DeviceCheck service for a token that proves "this is a real Apple device running the real Codex app", then sends that token plus a few basic facts to OpenAI.

## What it sends

- An Apple DeviceCheck token (opaque; you cannot read it).
- The app's bundle ID (`com.openai.codex`).
- Your system language(s), locale, and timezone.
- Your primary screen's width + height and scale factor.
- A random session ID that changes each time the app starts.
- How long DeviceCheck took to answer.

## What it does NOT send

- Your chat messages.
- Your files or folder names.
- Your username or hostname.
- Your list of installed apps or running processes.
- Your hardware serial number.

## Where it goes

- `chatgpt.com/backend-api/devicecheck` — registers the device token and sets a `_devicecheck` cookie (expires after 1 day).
- `chatgpt.com/backend-api/vs` — the CLI exchanges an attestation envelope here.
- Other OpenAI endpoints receive an `X-OAI-IS` integrity token and, for some requests, `x-sentinel-dc`.

## Other things the app sends

Separately from Sentinel-DC, Codex also uses:

- **Sentry** for crash/error reports (can include small memory dumps 0.1% of the time in production).
- **Statsig** for feature flags (has a stable random ID).
- **OpenTelemetry** for metrics and optional traces.
- **CES/Datadog-style logs** for app log lines.
- **CLI analytics events** (app used, requests, plugins, notifications, tool calls, accepted-line fingerprints).

## Can I reduce it?

Add this to `~/.codex/config.toml`:

```toml
[analytics]
enabled = false
```

This turns off the analytics-gated channels. It may not turn off DeviceCheck itself — no separate user switch was found.

## Should I worry?

For most people: it is narrower than Anthropic's `umber-finch` and does not inspect your files or chats. For privacy-sensitive users: treat Codex as a telemetry-enabled client and review the full report in [`privacy-impact.md`](privacy-impact.md).
