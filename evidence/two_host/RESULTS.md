# Two-host run — recorded values

Commit `eb29225`, engine `tau-lang 6ea436e8`, two separate virtual machines (4 vCPU / 16 GiB each,
root and own kernel), raw TCP over a private address with no TLS terminator and no proxy.

Genesis was generated once and copied byte-identically to both machines:

- network id `tau-crosshost-1`
- block 0 `a6e9a8ed736ac3f4a27a474a5d8602d354d9d8f99e31cbf4f52774a55fc7d9d4`
- initial state hash `bf0108a4050f5c3592d6f61c9fe7046cdcc7ca62671535b50bc1d005944bab5c`

Host B bootstrap value:

```json
[{"peer_id":"12D3KooWNUARPPD1W89yWp8FLPoXmC5z4y4YdGs9nbqHNVU1i4Pd",
  "addrs":["/ip4/<host-A-private-address>/tcp/4001"]}]
```

## 1. A transfer is applied and replicated

| step | value |
|---|---|
| tx | `859b22ad7c26210302f323693638776ded469e5e6e16a49c57060a70976c4ad4` (amount 1000) |
| block 1 | `74bce42b92d53ac5d835e13e22332f3d0d233ed506986fae6c42aba8653183b4` |
| balance on host A | `101000` |
| balance on host B | `101000` |

The faucet paid 100,000 on the first transaction touching the account, then the transfer added 1,000.

## 2. A rule committed on A is computed identically on B

Rule text:

```
always ( (i1[t]:bv[24] > { 0 }:bv[24]) -> (o10[t]:bv[24] = { 7 }:bv[24]) )
```

`tx_hash f9c39c112ec2025aaf26ad62357ce06d59124fa504c556cc245e161a83985d77`

| step | value |
|---|---|
| blocks | `total = 3` on both hosts |
| state hash | `71e68769e536c60f96d2e7a336d50c9ceb204880930cf8da87b2518eeb387521` on both |
| `gettaustate` | same clause appended to `rules_state` on both |

## 3. Cold restart, then a new transaction

Both machines were stopped and started again, containers restarted with `docker start`, then read:

- `total = 3`, tip `4867aad0…`, `state_hash 71e68769…`, balance `101000` — identical on both hosts
- host B log: `Added block #1`, `Added block #2`, then `Peer connected` again

A new transfer was then sent to prove live replication rather than state left on disk:

| step | value |
|---|---|
| tx | `40fed7bcc8880ef13d3fbc78aafa325cecac809b7e2ab251b6c9e1a3184528b9` (amount 555) |
| blocks | `total = 4` on both |
| state hash | `fc6883ee7a0eb2838788e5960c790fe2b69d3d63b6ddae3c88c099ad7eba4dbd` on both |
| balance | `101555` on both |

## Scope

This is a network of two nodes we ran ourselves, with our own genesis and no external validators.
It does not claim anything about the public `tau-testnet-v2` network.

## Operational notes

- Rule text must carry explicit types, for streams and for braced constants; untyped forms are
  rejected with `RULE_FRAGMENT`.
- The automated miner waits on its mempool threshold, so `createblock` against an empty mempool
  returns `MEMPOOL_EMPTY`; send a transaction and let the miner produce the block.
- Containers do not start automatically when a stopped machine is resumed.
- Building the standalone image needs more than 8 GiB. On an 8 GiB machine the build dies while
  linking nanobind: `exec` stops producing output, then the machine refuses to start with
  `agent session failed: transport error`. On 16 GiB the same build completes, with RAM fully used
  and swap peaking around 3.5 GiB.
