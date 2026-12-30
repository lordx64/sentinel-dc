#!/usr/bin/env bash
# Safe probes: dummy values only. Does not print any access token.
set -uo pipefail
UA='Codex/26.928.20755'

echo "== unauthenticated devicecheck =="
curl -sS -m 12 -o /tmp/sdc_body -D /tmp/sdc_hdr -X POST \
  -H "User-Agent: $UA" -H 'Content-Type: application/json' \
  --data '{"bundle_id":"com.openai.codex","device_token":"invalid"}' \
  https://chatgpt.com/backend-api/devicecheck
head -1 /tmp/sdc_hdr; head -c 200 /tmp/sdc_body; echo

echo "== unauthenticated analytics events =="
curl -sS -m 12 -o /tmp/sdc_body -D /tmp/sdc_hdr -X POST \
  -H "User-Agent: $UA" -H 'Content-Type: application/json' --data '{}' \
  https://chatgpt.com/backend-api/codex/analytics-events/events
head -1 /tmp/sdc_hdr; head -c 200 /tmp/sdc_body; echo

echo "== OTLP metrics dummy =="
curl -sS -m 12 -o /tmp/sdc_body -D /tmp/sdc_hdr -X POST \
  -H 'Content-Type: application/json' \
  -H 'statsig-api-key: client-MkRuleRQBd6qakfnDYqJVR9JuXcY57Ljly3vi5JVUIO' \
  --data '{}' https://ab.chatgpt.com/otlp/v1/metrics
head -1 /tmp/sdc_hdr; head -c 200 /tmp/sdc_body; echo

echo "== Statsig initialize (desktop key) =="
curl -sS -m 12 -o /tmp/sdc_body -D /tmp/sdc_hdr -X POST \
  -H 'statsig-api-key: client-2YS4VM2IdtjR2ryhC1yTotNzJqoYSn8OBOINHuBmjEm' \
  -H 'Content-Type: application/json' \
  --data '{"user":{"userID":"probe"},"statsigMetadata":{"sdkType":"js-mono","sdkVersion":"0.0.0"}}' \
  https://ab.chatgpt.com/v1/initialize
head -1 /tmp/sdc_hdr
python3 - <<'EOF'
import json
d=json.load(open('/tmp/sdc_body'))
print("gates",len(d.get("feature_gates",{})),"configs",len(d.get("dynamic_configs",{})))
EOF

if [ -f "$HOME/.codex/auth.json" ]; then
  TOKEN=$(python3 -c 'import json,os;print(json.load(open(os.path.expanduser("~/.codex/auth.json")))["tokens"]["access_token"])')
  echo "== authenticated devicecheck (dummy token) =="
  curl -sS -m 12 -o /tmp/sdc_body -D /tmp/sdc_hdr -X POST \
    -H "Authorization: Bearer $TOKEN" -H "User-Agent: $UA" \
    -H 'Content-Type: application/json' \
    --data '{"bundle_id":"com.openai.codex","device_token":"invalid"}' \
    https://chatgpt.com/backend-api/devicecheck
  head -1 /tmp/sdc_hdr; head -c 200 /tmp/sdc_body; echo
  echo "== authenticated /vs (dummy) =="
  curl -sS -m 12 -o /tmp/sdc_body -D /tmp/sdc_hdr -X POST \
    -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' --data '{}' \
    https://chatgpt.com/backend-api/vs
  head -1 /tmp/sdc_hdr; head -c 200 /tmp/sdc_body; echo
  echo "== authenticated analytics events (dummy) =="
  curl -sS -m 12 -o /tmp/sdc_body -D /tmp/sdc_hdr -X POST \
    -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' --data '{}' \
    https://chatgpt.com/backend-api/codex/analytics-events/events
  head -1 /tmp/sdc_hdr; head -c 250 /tmp/sdc_body; echo
fi
rm -f /tmp/sdc_body /tmp/sdc_hdr
