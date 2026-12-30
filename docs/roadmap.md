# Roadmap

- [ ] Live proxy capture of a full `attestation/generate` → `/vs` → `x-oai-attestation` cycle.
- [ ] Confirm whether `[analytics] enabled = false` stops `_devicecheck` registration.
- [ ] Reverse the `/vs` request/response schema from a live capture.
- [ ] Compare Windows and Linux builds (binary hashes, addon presence, feature flags).
- [ ] Decode `ois1` segment semantics with server cooperation or multiple captures.
- [ ] Audit `accepted_line_fingerprint_event_requests` payload.
- [ ] Check `otel` defaults for `log_user_prompt` / `log_agent_responses`.
- [ ] Track changes across future Codex releases (hash diff + string diff).
- [ ] Add a machine-readable `evidence/verification.json` per release.
