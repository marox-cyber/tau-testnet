#!/usr/bin/env python3
"""Reproduce the bv[24] split/royalty arithmetic measured on the pinned engine.

The engine evaluates ``(i1 * bps) / 10000`` with every operand and intermediate in
``bv[24]``. ``bv[24]`` holds 0..16,777,215, so the product wraps silently before the
division. Nothing in the engine reports the wrap: the rule still evaluates, and the
result is simply wrong above a threshold that depends on ``bps``.

Measured on ``IDNI/tau-testnet@2458705`` with ``tau-lang 6ea436e8`` and reproduced
here in plain Python with mod-2**24 arithmetic:

    101    -> 20
    1000   -> 200
    8388   -> 1677
    8389   -> 0        <- first wrong answer, silent
    10000  -> 322

Run: python3 evidence/arithmetic/split_check.py
Exit code is non-zero if any recorded value stops reproducing.
"""

from __future__ import annotations

import sys

WIDTH = 24
MOD = 1 << WIDTH
BPS_DENOMINATOR = 10_000


def engine_split(amount: int, bps: int) -> int:
    """The shape the rule text uses today: product then division, all in bv[24]."""
    return ((amount * bps) % MOD) // BPS_DENOMINATOR


def wide_split(amount: int, bps: int) -> int:
    """Same ratio computed in bv[64] and narrowed afterwards."""
    product = (amount * bps) % (1 << 64)
    return product // BPS_DENOMINATOR


def divide_first(amount: int, bps: int) -> int:
    """floor-exact only when bps/10000 is already in lowest terms (e.g. 2000 -> 2/5)."""
    num, den = bps, BPS_DENOMINATOR
    g = num
    while g > 1 and (num % g or den % g):
        g -= 1
    return (amount // (den // g)) * (num // g)


# amount, bps, value printed by the engine on 2458705
RECORDED = [
    (101, 2000, 20),
    (1000, 2000, 200),
    (8388, 2000, 1677),
    (8389, 2000, 0),
    (10_000, 2000, 322),
]


def main() -> int:
    failures = 0
    print(f"{'amount':>8}  {'bps':>5}  {'engine bv[24]':>13}  {'bv[64]':>8}  {'divide-first':>12}  recorded")
    for amount, bps, expected in RECORDED:
        got = engine_split(amount, bps)
        ok = got == expected
        failures += 0 if ok else 1
        print(
            f"{amount:>8}  {bps:>5}  {got:>13}  {wide_split(amount, bps):>8}  "
            f"{divide_first(amount, bps):>12}  {expected}{'' if ok else '  MISMATCH'}"
        )

    # The wrap point for 2000 bps is the first amount whose product exceeds the width.
    limit = MOD // 2000
    print()
    print(f"first amount that overflows for 2000 bps: {limit + 1} "
          f"(product {(limit + 1) * 2000} > {MOD - 1})")
    if engine_split(limit, 2000) != 1677:
        print("unexpected value at the last correct amount")
        failures += 1
    if engine_split(limit + 1, 2000) != 0:
        print("unexpected value at the first overflowing amount")
        failures += 1

    print()
    print(f"FAILURES: {failures}")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
