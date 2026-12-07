# Evidence

Reproducible records for the claims made in the bounty threads. Nothing here changes product code;
the directory exists so a reviewer can re-run the measurements instead of trusting a comment.

- `arithmetic/split_check.py` — the `bv[24]` split arithmetic, in plain Python with mod-2^24
  semantics. Prints the same values the engine produced and fails if any of them move.
- `two_host/` — scripts and recorded values for the two-host composition run: two nodes on separate
  kernels, raw TCP, one shared genesis, identical block hashes, balances and `state_hash`.
- `reorg/` — the same two hosts with competing branches: the reorg itself, what the abandoned branch keeps
  in the state database, and a row-by-row journal comparison (`result_fp` matches, `journal_head` is
  node-local).

## Run the arithmetic check

```bash
python3 evidence/arithmetic/split_check.py
```

Expected: `FAILURES: 0`, with `8389 -> 0` while the same ratio in `bv[64]` gives `1677`.

## Run the two-host comparison

```bash
# on host A, once
TAU_EVIDENCE_DATA=/data bash evidence/two_host/genesis.sh

# copy /data/genesis.json to host B (byte-identical, or the handshake is rejected)

# on host A
TAU_EVIDENCE_DATA=/data bash evidence/two_host/start_node.sh a

# on host B, with host A's private address and peer id
TAU_EVIDENCE_DATA=/data bash evidence/two_host/start_node.sh b \
  '[{"peer_id":"12D3KooW...","addrs":["/ip4/10.0.0.11/tcp/4001"]}]'

# compare the two machines
bash evidence/two_host/verify.sh 65432        # host A
bash evidence/two_host/verify.sh 65433        # host B
```

`two_host/RESULTS.md` holds the values from the run recorded on 6 Dec 2026 at `eb29225`, including
what did not work.
