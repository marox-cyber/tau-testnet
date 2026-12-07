#!/usr/bin/env python3
"""Send n transfers from the funded account and wait for the chain to grow.

Run inside the node container (the CLI ships in the image):

    /opt/venv/bin/python mine.py <rpc-port> <n> [base-amount]

Data directory comes from TAU_DATA (default /app/tau-testnet/data); it must hold
`acct.json` (the funded account) and `recipient.pub`, or a recipient is created.
Prints one JSON line with rows/height/state/tip so two hosts can be compared.
"""
import json
import os
import subprocess
import sys
import time

PY = "/opt/venv/bin/python"
DATA = os.environ.get("TAU_DATA", "/app/tau-testnet/data")


def cli(*args, port=None):
    cmd = [PY, "-m", "tau_testnet_cli.cli", "--json", "--timeout", "40"]
    if port:
        cmd += ["--port", str(port)]
    out = subprocess.run(cmd + list(args), capture_output=True, text=True)
    s = (out.stdout or "").strip()
    for _ in range(3):
        try:
            s = json.loads(s)
        except Exception:
            break
        if isinstance(s, (dict, list)):
            return s
    return {}


def chain(port):
    blocks = ((cli("blocks", port=port).get("data") or {}).get("blocks") or [])
    last = blocks[-1] if blocks else {}
    header = last.get("header") or {}
    return {
        "rows": len(blocks),
        "height": header.get("block_number"),
        "state": (header.get("state_hash") or "")[:24],
        "tip": (last.get("block_hash") or "")[:20],
    }


def recipient():
    path = os.path.join(DATA, "recipient.pub")
    if os.path.exists(path):
        return open(path).read().strip()
    out = subprocess.run([PY, "-m", "tau_testnet_cli.cli", "keys", "new", "--json"],
                         capture_output=True, text=True).stdout
    pub = json.loads(out)["public_key_hex"]
    open(path, "w").write(pub)
    return pub


def main() -> int:
    port = sys.argv[1]
    count = int(sys.argv[2])
    base = int(sys.argv[3]) if len(sys.argv) > 3 else 100
    priv = json.load(open(os.path.join(DATA, "acct.json")))["private_key_hex"]
    to = recipient()
    start = chain(port).get("height") or 0
    for i in range(count):
        p = subprocess.run(
            [PY, "-m", "tau_testnet_cli.cli", "tx", "send", "--json", "--timeout", "40", "--port", port,
             "--privkey", priv, "--to", to, "--amount", str(base + i), "--fee", "10"],
            capture_output=True, text=True)
        if '"error"' in (p.stdout or ""):
            print("send refused:", (p.stdout or "")[-160:].replace("\n", " "), file=sys.stderr)
        time.sleep(5)
    deadline = time.time() + 180
    while time.time() < deadline and (chain(port).get("height") or 0) < start + count:
        time.sleep(5)
    print(json.dumps({"port": port, "from": start, **chain(port)}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
