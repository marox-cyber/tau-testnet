#!/usr/bin/env bash
# Start one node for the reorg measurement, on its own database, listening on all interfaces.
#
#   ./run_node.sh a.db                 # isolated: no bootstrap, no stored peers dialed
#   ./run_node.sh b.db <peer_id> <ip> <port>   # joins the first node over raw TCP
#
# The identity is ephemeral on purpose: a second node started in the same directory would
# otherwise inherit the first one's libp2p identity and refuse to dial it.
set -uo pipefail
DB=${1:?database file name}
PEER=${2:-}
IP=${3:-}
PORT=${4:-4001}
D=${TAU_DATA_HOST:-/home/boxd/tau}
IMG=${TAU_IMG:-tau-testnet:local}
RPC=${TAU_RPC_PORT:-65432}

BOOTSTRAP=""; ISOLATED="--isolated"
if [ -n "$PEER" ]; then
  # the multiaddr needs /ip4/<ip>/tcp/<port>; "/ip4/<ip>:<port>" is refused as "not IPv4"
  BOOTSTRAP="[{\"peer_id\":\"$PEER\",\"addrs\":[\"/ip4/$IP/tcp/$PORT\"]}]"
  ISOLATED="--no-isolated"
fi

docker rm -f taunode >/dev/null 2>&1 || true
docker run -d --name taunode --network host -v "$D":/app/tau-testnet/data \
  ${BOOTSTRAP:+-e TAU_BOOTSTRAP_PEERS="$BOOTSTRAP"} \
  -e TAU_MINING_ENABLED=true \
  -e TAU_MINER_PRIVKEY_PATH=/app/tau-testnet/data/miner.key \
  -e TAU_MINER_PUBKEY_PATH=/app/tau-testnet/data/miner.pub \
  -e TAU_DB_PATH="/app/tau-testnet/data/$DB" \
  --workdir /app/tau-testnet --entrypoint /opt/venv/bin/python "$IMG" \
  -m tau_testnet_cli.cli node run --port "$RPC" --listen "0.0.0.0:$PORT" --miner $ISOLATED >/dev/null

sleep 30
docker logs taunode 2>&1 | grep -oE 'peer_id=12D3[A-Za-z0-9]+|Genesis provisioned[^$]*' | head -2
