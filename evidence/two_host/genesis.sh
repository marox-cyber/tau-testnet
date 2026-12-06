#!/usr/bin/env bash
# Generates the network artifacts both nodes must share: validator keys and genesis.json.
# Run once, on one machine, then copy genesis.json to the other machine byte-identically.
set -euo pipefail

DATA="${TAU_EVIDENCE_DATA:-/data}"
IMAGE="${TAU_EVIDENCE_IMAGE:-tau-testnet:local}"
NETWORK_ID="${TAU_EVIDENCE_NETWORK_ID:-tau-evidence}"

docker run --rm -v "$DATA":/data -w /app/tau-testnet "$IMAGE" bash -c "
  set -e
  python scripts/generate_miner_keys.py
  cp test_miner.key test_miner.pub /data/
  PUB=\$(cat test_miner.pub)
  echo \"validator=\$PUB\"
  python scripts/gen_genesis.py \
    --validator-key \"\$PUB\" \
    --network-id '$NETWORK_ID' \
    --base-fee 10 \
    --faucet-amount 100000 \
    --genesis-rules-path genesis.tau \
    --genesis-consensus-path genesis_consensus.tau \
    --out /data/genesis.json
"
ls -l "$DATA/genesis.json"
