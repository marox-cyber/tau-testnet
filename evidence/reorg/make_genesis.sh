#!/usr/bin/env bash
# Create one genesis, one miner key and one funded account in $TAU_DATA_HOST.
# Run once on the first machine; copy the directory to the second machine afterwards
# so both nodes hold the SAME genesis file (regenerating it gives a different chain).
#
#   TAU_DATA_HOST=/home/boxd/tau TAU_IMG=tau-testnet:local ./make_genesis.sh
#
# Prints the genesis state hash and the funded account prefix. Never prints a private key.
set -uo pipefail
D=${TAU_DATA_HOST:-/home/boxd/tau}
IMG=${TAU_IMG:-tau-testnet:local}
NETWORK=${TAU_NETWORK_ID:-tau-reorg-evidence}
mkdir -p "$D"

docker run --rm -v "$D":/app/tau-testnet/data --workdir /app/tau-testnet \
  --entrypoint /bin/bash "$IMG" -c "
  set -e
  /opt/venv/bin/python scripts/generate_miner_keys.py >/dev/null 2>&1
  cp test_miner.key data/miner.key; cp test_miner.pub data/miner.pub
  /opt/venv/bin/python -m tau_testnet_cli.cli keys new --json > data/acct.json
  APUB=\$(/opt/venv/bin/python -c 'import json;print(json.load(open(\"data/acct.json\"))[\"public_key_hex\"])')
  echo \"\$APUB\" > data/acct.pub
  /opt/venv/bin/python scripts/gen_genesis.py --validator-key \"\$(cat data/miner.pub)\" \
    --account \"\$APUB\":1000000 --network-id '$NETWORK' --base-fee 10 --faucet-amount 0 \
    --genesis-rules-path genesis.tau --genesis-consensus-path genesis_consensus.tau \
    --out data/genesis.json >/dev/null
  state=\$(/opt/venv/bin/python -c 'import json;g=json.load(open(\"data/genesis.json\"));print(g[\"block_0\"][\"header\"][\"state_hash\"])')
  echo \"genesis state_hash: \$state\"
  echo \"account: \${APUB:0:24}\"
"
