#!/usr/bin/env bash
# Rebuilds the contracts from source with the recorded compiler settings (foundry.toml: solc 0.8.30, cancun, optimizer 200)
# and compares the result with the runtime code deployed on-chain. Needs only public RPCs (no key).
# Immutables (addresses, timers) are written into the runtime code at deployment, so those byte ranges are masked on both
# sides; every other byte, including the compiler's metadata hash (which commits to the source and settings), must match.
# Usage: script/verify_build.sh        Exit code 0 only if every contract matches.
set -uo pipefail; cd "$(dirname "$0")/.."
source deployments.env
LASNA_RPC=${LASNA_RPC:-https://lasna-rpc.rnk.dev/}
BASE_SEPOLIA_RPC=${BASE_SEPOLIA_RPC:-https://sepolia.base.org}
UNICHAIN_SEPOLIA_RPC=${UNICHAIN_SEPOLIA_RPC:-https://sepolia.unichain.org}
forge build --force >/dev/null 2>&1 || { echo "forge build failed"; exit 1; }
fail=0
check() { # name artifact address rpc
  local code; code=$(cast code "$3" --rpc-url "$4") || { echo "FAIL  $1: could not read code from $4"; fail=1; return; }
  python3 -I - "$1" "$2" "$3" "$code" <<'PY' || fail=1
import json, sys, subprocess
name, art, addr, onchain = sys.argv[1:5]
a = json.load(open(art))["deployedBytecode"]
local = bytes.fromhex(a["object"][2:]); chain = bytes.fromhex(onchain[2:])
rng = [(r["start"], r["start"] + r["length"]) for v in (a.get("immutableReferences") or {}).values() for r in v]
def mask(b):
    b = bytearray(b)
    for s, e in rng: b[s:e] = bytes(e - s)
    return bytes(b)
def h(b): return subprocess.check_output(["cast", "keccak", "0x" + b.hex()]).decode().strip()
if len(local) != len(chain): print(f"FAIL  {name} {addr}: length {len(local)} local vs {len(chain)} on-chain"); sys.exit(1)
ok = mask(local) == mask(chain)
print(f"{'OK  ' if ok else 'FAIL'}  {name} {addr}: {len(local)} bytes, {len(rng)} immutable slots masked, masked hash {h(mask(chain))[:18]}...")
sys.exit(0 if ok else 1)
PY
}
check "CatenaReactive (Lasna)"                   out/CatenaReactive.sol/CatenaReactive.json "$REACTIVE"      "$LASNA_RPC"
check "CatenaPool (Base Sepolia)"                out/CatenaPool.sol/CatenaPool.json         "$POOL_BASE"     "$BASE_SEPOLIA_RPC"
check "CatenaPool (Unichain Sepolia)"            out/CatenaPool.sol/CatenaPool.json         "$POOL_UNI"      "$UNICHAIN_SEPOLIA_RPC"
check "CatenaPool collateral-only (Unichain)"    out/CatenaPool.sol/CatenaPool.json         "$POOL_UNI_COLL" "$UNICHAIN_SEPOLIA_RPC"
check "CreditLinePool (Base Sepolia)"            out/CreditLinePool.sol/CreditLinePool.json "$POOL_LINE"     "$BASE_SEPOLIA_RPC"
[ $fail -eq 0 ] && echo "All deployed contracts match the source in this repo." || echo "MISMATCH: see FAIL lines above."
exit $fail
