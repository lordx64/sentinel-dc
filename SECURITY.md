# Security Policy

## Reporting

This is a privacy/reverse-engineering research repo, not a product. If you find a security issue in the **analysis** (e.g., accidental secret in a commit), open a private security advisory or contact the maintainer.

If you find a security issue in **OpenAI Codex**, report it to OpenAI's security/bug-bounty program.

## Handling sensitive artifacts

Never commit:

- `~/.codex/auth.json` (access/refresh/id tokens)
- `~/Library/Application Support/Codex/Default/Cookies` (encrypted cookie values)
- `~/Library/Application Support/Codex/sentry/scope_v3.json` (user/account ids, breadcrumbs)
- Real DeviceCheck tokens or `_devicecheck` cookie values
- Real `X-OAI-IS` / `x-oai-attestation` values
- Full `logs_2.sqlite` or `~/Library/Logs/com.openai.codex` without redaction

## Scope

In scope: client-side static analysis, local artifact observation, safe endpoint probing with dummy values.

Out of scope: forging devices, bypassing attestation, replaying tokens, evading anti-abuse.
