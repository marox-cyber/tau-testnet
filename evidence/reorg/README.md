# Reorg and journal evidence — how to reproduce it

Four scripts, one genesis, two nodes. They produce the numbers posted on #42: a chain reorganization on separate
machines, the abandoned branch's fate in the database, and a row-by-row journal comparison between the two hosts.

```
make_genesis.sh   once, on host A; then copy the data directory to host B
run_node.sh       one node on one database; isolated, or joining the other host
mine.py           n transfers on a node, then report rows/height/state/tip
journal_dump.py   read a state database and print head, commits and journal rows
```

## Order of operations

```bash
# host A — creates miner key, funded account, genesis
TAU_DATA_HOST=/home/boxd/tau ./make_genesis.sh

# host A — start isolated, then build 4 transfers
TAU_DATA_HOST=/home/boxd/tau ./run_node.sh a.db
/opt/venv/bin/python mine.py 65432 4 100        # inside the node container

# host B — same data directory copied over (same genesis file!), own database
TAU_DATA_HOST=/home/boxd/tau ./run_node.sh b.db
/opt/venv/bin/python mine.py 65432 6 300

# host B — restart and join host A over raw TCP
TAU_DATA_HOST=/home/boxd/tau ./run_node.sh b.db <A-peer-id> <A-private-ip> 4001

# both hosts — compare
/opt/venv/bin/python journal_dump.py /app/tau-testnet/data/a.db hostA
/opt/venv/bin/python journal_dump.py /app/tau-testnet/data/b.db hostB
```

`mine.py` and `journal_dump.py` run inside the node container (`docker exec taunode /opt/venv/bin/python …`), because
the CLI and the SQLite driver ship in the image.

## What the run produced (7 Dec 2026, `IDNI/tau-testnet@eb29225`)

| | host A | host B |
|---|---|---|
| size | 4 vCPU / 16 GiB | 4 vCPU / 16 GiB |
| private address | `10.122.22.201` | `10.122.176.120` |
| before the branches met | height 4, tip `992872d2…`, state `b7874167…` | height 5, tip `391a8e9f…`, state `8cb6cf6e…` |
| after B joined | height 5, tip `391a8e9f…`, state `8cb6cf6e…` — A adopted B's branch | unchanged |

After the switch, both databases held **10 block rows** (both branches), **6 commit rows** (canonical only) and
**16 journal rows**; all 16 carried the same `result_fp` on both hosts, while `journal_head` differed for every
commit (`f1c346fb…` vs `a907b5cf…` at genesis, `1b433b28…` vs `1e4f7a8e…` at the head). The abandoned branch kept
its blocks and lost its commits and journal rows.

## Traps that cost time, recorded so they do not cost it again

- The bootstrap address must be a multiaddr: `/ip4/<ip>/tcp/<port>`. `/ip4/<ip>:<port>` is refused with
  `base address '…' is not IPv4`.
- The image entrypoint is `tau-node-entrypoint` and it eats arguments; containers that run anything else need
  `--entrypoint /bin/bash` or `--entrypoint /opt/venv/bin/python`.
- A node binds its websocket two ports above `--port`, so two nodes on one host need RPC ports at least three apart.
- `tx send` reads `--port` **after** the subcommand; the parent value is ignored.
- Two nodes started in the same directory share the persisted libp2p identity unless one is given
  `--ephemeral-identity`; the second then listens with the first one's peer id and cannot dial it.
- A transfer whose recipient is the sender's own key is refused `TX_INVALID` before it reaches the mempool.
- Files the container writes are root-owned; `chmod 644` before copying `miner.key` between machines.

## What this does not show

- One reorg, one genesis, one validator key installed on both machines: this shows fork choice and state determinism,
  not multi-validator liveness.
- Only `blocks`, `block_commits_v1`, `tau_journal_v1` and `chain_state` are compared.
- A fresh node's catch-up replay is **not** demonstrated: that path stopped at header sync and is reported as
  unmeasured, not as working.
