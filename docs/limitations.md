# Limitations and Open Questions

- Exact `/backend-api/vs` request/response schema and why it returned 404 on the test account/build.
- Server-side retention and use of DeviceCheck tokens and integrity state.
- Whether `[analytics] enabled = false` stops DeviceCheck registration/attestation in every path.
- Whether `log_user_prompt` / `log_agent_responses` default on or off.
- Exact payload of `accepted_line_fingerprint_event_requests`.
- Windows/Linux runtime behavior was not executed; only static code paths analyzed.
- Contents of `ois1` segments beyond format/regex.
- Whether Windows ships a different attestation mechanism outside this macOS bundle.
- Live capture of `x-sentinel-dc` and `X-OAI-IS` on the wire was not performed in this pass; local cookie/log evidence and code paths were.
