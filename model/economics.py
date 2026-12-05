"""Limit-sizing check: what does it cost an attacker to reach each tier, compared with the unsecured limit the tier unlocks?

Run:  .venv/bin/python model/economics.py

Everything derived here comes from the shipped model and the contract's state machine (model/replay.py mirrors CatenaReactive):
how many on-time repayments, and how much waiting, a clean wallet needs to reach each tier. The break-even is a rule of thumb, not a
measurement: a wallet that climbs to tier t and then defaults walks away with the unsecured limit L_t, so the climb only deters that
if it costs the borrower at least L_t. The script reports the cost per on-time cycle at which a bust-out just breaks even.
No fee, interest or gas figure is assumed; read the result as "what each cycle must cost", then compare with your own numbers.
"""
import json
import pathlib
import sys

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import replay as R  # noqa: E402  (also imports train)

ROOT = pathlib.Path(__file__).resolve().parent.parent
W = json.load(open(ROOT / "model/weights.json"))
Q = (np.array(W["W1"]), np.array(W["b1"]), np.array(W["W2"]), W["b2"])
LIMITS = [4, 20, 50, 100]  # total unsecured limit per tier, in units (src/CatenaReactive.sol tierLimit)
UNIT = R.ETH


def climb(raise_period, cycle_gap, max_cycles=60):
    """Clean wallet: borrow 1 unit, repay it on time, wait `cycle_gap` seconds, repeat.
    Returns {tier: (on-time repayments, seconds since first event)} for the first time each tier is reached."""
    p = R.Passport()
    R.RAISE_PERIOD = raise_period
    ts = R.BASE_TS
    t0 = ts
    reached = {}
    for n in range(1, max_cycles + 1):
        R.step(p, Q, R.BORROW, UNIT, False, ts)
        R.step(p, Q, R.REPAY, UNIT, False, ts + 1)
        if p.tier not in reached and p.tier > 0:
            reached[p.tier] = (n, ts + 1 - t0)  # seconds from the first event to the repayment that lifted the tier
        ts += max(cycle_gap, 2)
        if p.tier == 3:
            break
    return reached


def report(title, raise_period, cycle_gap):
    r = climb(raise_period, cycle_gap)
    print(f"\n{title}\n(raise period {raise_period} s, one borrow-and-repay cycle every {cycle_gap} s)\n")
    print("| Tier | Unsecured limit | On-time repayments to reach it | Time to reach it | Break-even cost per cycle (limit / repayments) |")
    print("|---|---|---|---|---|")
    for t in (1, 2, 3):
        if t not in r:
            print(f"| {t} | {LIMITS[t]} | not reached in 60 cycles | | |")
            continue
        n, secs = r[t]
        print(f"| {t} | {LIMITS[t]} | {n} | {secs} s ({secs/3600:.2f} h) | {LIMITS[t]/n:.2f} units |")
    return r


if __name__ == "__main__":
    print("Derived from model/weights.json and the contract state machine (model/replay.py). Units are the pool's units (tier limits 4/20/50/100).")
    report("A. Testnet deployment timing", raise_period=15, cycle_gap=40)
    report("B. Same model with a one-day raise period (an illustrative pilot setting, not deployed)", raise_period=86400, cycle_gap=86400)
