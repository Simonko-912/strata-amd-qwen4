#!/bin/bash
# Strata on 8080 (production): 128k context, q4_0 KV, API key, no vision yet.
# Needs the render group for /dev/kfd; sg applies it without a re-login.
if curl -s -m 2 http://127.0.0.1:8080/health 2>/dev/null | grep -q '"service": "strata"'; then
  echo "Strata already running."
  exit 0
fi
cd "$HOME/strata" || exit 1
KEY=$(head -1 "$HOME/llama.cpp/api-key.txt")
setsid sg render -c "cd /home/simonko/strata && exec terminal/.venv/bin/python terminal/serve/server.py --engine strata --config strata-qwen4-8081.json --port 8080 --api-key '$KEY'" \
  > /tmp/strata-server.log 2>&1 < /dev/null &
echo "Strata starting on http://127.0.0.1:8080/"
