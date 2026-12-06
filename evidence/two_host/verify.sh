#!/usr/bin/env bash
# Prints the numbers a two-host comparison needs: block count, tip hash, state hash, balance.
# Run it on each machine with that machine's RPC port and compare the two outputs.
set -euo pipefail

PORT="${1:?usage: verify.sh <rpc-port> [address] [container]}"
ADDRESS="${2:-}"
CONTAINER="${3:-}"

run_cli() {
  if [ -n "$CONTAINER" ]; then
    docker exec "$CONTAINER" python -m tau_testnet_cli.cli --port "$PORT" "$@"
  else
    python -m tau_testnet_cli.cli --port "$PORT" "$@"
  fi
}

echo "--- blocks ---"
run_cli --json blocks | python3 -c '
import json, sys
d = json.load(sys.stdin)
blocks = d["data"]["blocks"]
print("total:", d["data"]["total"])
print("tip:", blocks[-1]["block_hash"])
print("state_hash:", blocks[-1]["state_header"]["state_hash"] if "state_header" in blocks[-1] else blocks[-1].get("state_hash", "n/a"))
'

if [ -n "$ADDRESS" ]; then
  echo "--- balance ---"
  run_cli --json balance "$ADDRESS" | python3 -c 'import json,sys; print(json.load(sys.stdin)["data"])'
fi
