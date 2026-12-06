#!/usr/bin/env bash
# Builds the two-host evidence for the composition claim.
#
# Two nodes must run on *different kernels* to be meaningful evidence, so each step below is
# meant to be run on a separate machine. Nothing here names a provider: any two Linux hosts
# that share a network and can run Docker will do.
#
# Run order:
#   machine A: bash genesis.sh /data            # once; produces genesis.json + validator keys
#   copy /data/genesis.json to machine B        # byte-identical on both, or the handshake fails
#   machine A: bash start_node.sh a             # mining node, listens on 0.0.0.0:4001
#   machine B: bash start_node.sh b '<json>'    # bootstrap JSON, see below
#   either:    bash verify.sh <rpc-port>        # prints block count, tip hash, balance
#
# Bootstrap value for machine B (addresses are the private ones):
#   '[{"peer_id":"12D3KooW...","addrs":["/ip4/10.0.0.11/tcp/4001"]}]'
# A bare multiaddr string is rejected with: Bootstrap peer entries must be dictionaries.
set -euo pipefail

ROLE="${1:?usage: start_node.sh a|b [bootstrap-json]}"
PEER_JSON="${2:-}"
DATA="${TAU_EVIDENCE_DATA:-/data}"
IMAGE="${TAU_EVIDENCE_IMAGE:-tau-testnet:local}"
NAME="tau-evidence-$ROLE"

if [ "$ROLE" = "a" ]; then
  LISTEN=/ip4/0.0.0.0/tcp/4001
  RPC=65432
  MINING=true
  BOOT='[]'
else
  LISTEN=/ip4/0.0.0.0/tcp/4002
  RPC=65433
  MINING=false
  BOOT="${PEER_JSON:?role b needs the bootstrap JSON array}"
fi

docker rm -f "$NAME" >/dev/null 2>&1 || true
docker run -d --name "$NAME" --network host \
  -v "$DATA":/data \
  -e TAU_NETWORK_ID=tau-evidence \
  -e TAU_MINING_ENABLED="$MINING" \
  -e TAU_BOOTSTRAP_PEERS="$BOOT" \
  -e TAU_NETWORK_LISTEN="$LISTEN" \
  -e TAU_HOST=0.0.0.0 -e TAU_PORT="$RPC" \
  -e TAU_DB_PATH="/data/node-$ROLE.db" \
  "$IMAGE" \
  bash -c 'mkdir -p data && cp /data/genesis.json data/genesis.json && python server.py'

sleep 25
docker logs "$NAME" 2>&1 | grep -Ei 'peer|listening|miner|error' | tail -12
