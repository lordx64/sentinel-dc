# Contributing

1. Open an issue with the build version and what changed.
2. Re-run `scripts/verify.sh` and `scripts/probe.sh`.
3. Update hashes in `evidence/hashes.txt` and findings in `docs/`.
4. Never commit real tokens, cookies, account IDs, emails, or unredacted logs.

## Style

- Keep claims separated into **confirmed by code**, **observed locally**, and **unknown**.
- Prefer exact strings/headers/endpoints over paraphrase.
- Redact personal data with `<redacted>`.
