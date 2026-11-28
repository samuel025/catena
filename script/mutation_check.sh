#!/usr/bin/env bash
# Mutation check: break one safety rule at a time and confirm the test suite fails.
# Works on a throwaway copy of src/ and test/, so the repository is never modified.
# Run: script/mutation_check.sh                                   (whole suite)
#      ONLY=test/Invariant.t.sol script/mutation_check.sh          (one test file)
set -euo pipefail; cd "$(dirname "$0")/.."
ROOT=$PWD
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
cp -r src test foundry.toml "$WORK"/; ln -s "$ROOT/lib" "$WORK/lib"; mkdir -p "$WORK/model"; cp model/*.json "$WORK/model/" 2>/dev/null || true

# file # exact text # replacement # what the mutation breaks   ('#' separates fields; patterns may contain '|')
MUTANTS=(
  "src/CatenaCredit.sol#if (version <= scoreVersion[borrower]) return;#// mutated#stale callbacks overwrite newer quotas"
  "src/CatenaCredit.sol#if (paused || defaultFlagged[borrower]) return 0;#if (paused) return 0;#a local default flag no longer removes unsecured credit"
  "src/CatenaCredit.sol#if (paused || defaultFlagged[borrower]) return 0;#if (defaultFlagged[borrower]) return 0;#a paused (removed) pool keeps lending unsecured"
  "src/CatenaCredit.sol#if (version <= configVersion) return;#// mutated#a delayed configuration can un-pause a removed pool"
  "src/CatenaReactive.sol#if (pools.length >= MAX_POOLS) revert TooManyPools();#// mutated#more pools than the gas limit allows can be admitted"
  "src/CatenaReactive.sol#_sendConfig(id, 0, true); // pause#// mutated#removing a pool does not pause it"
  "src/CatenaReactive.sol#_sendConfig(id, starterFor(shareBps), false);#_sendConfig(id, tierLimit[0], false);#a new pool gets the whole tier-0 limit as its starter"
  "src/CatenaReactive.sol#uint64 internal constant CONFIG_GAS = 300_000;#uint64 internal constant CONFIG_GAS = 100_000;#configuration callbacks ask for too little gas and are never relayed"
  "src/CatenaPool.sol#if (defaultFlagged[borrower] && owed[borrower] > 0) return 0;#// mutated#a defaulter who still owes can borrow against collateral"
  "src/CatenaPool.sol#if (newOwed > limit)#if (newOwed > limit + 1 ether)#the pool lends past the limit"
  "src/CatenaReactive.sol#if (p.defaulted) return 0;#// mutated#the default rule stops forcing tier 0"
  "src/CatenaReactive.sol#return p.tier + 1;#return modelTier;#raises skip the one-tier-per-period climb"
  "src/CatenaReactive.sol#return p.defaulted ? 0 : tierLimit#return tierLimit#callbacks give defaulters a quota"
  "src/CatenaReactive.sol#if (seen[key]) return;#// mutated#duplicate events are counted twice"
  "src/CatenaReactive.sol#int256(uint256(p.late) * 1024 / tot)#int256(uint256(on) * 1024 / tot)#the late-ratio input is inverted, breaking monotonicity"
  "src/CatenaReactive.sol#if (shareBps > MAX_BPS - allocatedBps) revert#if (false) revert#a pool can take more than the reserve"
  "src/CatenaReactive.sol#allocatedBps += shareBps;#// mutated#the reserve can be issued twice"
  "src/CatenaReactive.sol#* pools[poolId].shareBps / MAX_BPS#/ 2#quotas ignore each pool's share"
  "src/CatenaReactive.sol#if (!pools[idx - 1].trusted) return;#// mutated#an untrusted pool can change records"
  "src/CatenaReactive.sol#if (idx == 0 || !pools[idx - 1].active) return;#if (idx == 0) return;#a removed pool's events still count"
  "src/CatenaReactive.sol#if (pools[i].active) _callback#_callback#a removed pool still receives callbacks"
  "src/CatenaReactive.sol#            _sync(borrower, idx - 1);\n            return;#            _sync(borrower, idx - 1);#a sync request falls through into scoring"
  "src/CatenaReactive.sol#if (last != 0 && block.timestamp < last + SYNC_COOLDOWN) return;#// mutated#Lasna resends a quota on every sync request"
  "src/CatenaCredit.sol#if (syncsInWindow >= MAX_SYNCS_PER_WINDOW) revert#if (false) revert#many wallets can spam syncs without limit"
)

caught=0; missed=0
for m in "${MUTANTS[@]}"; do
  IFS='#' read -r file from to why <<<"$m"
  from=$(printf '%b' "$from"); to=$(printf '%b' "$to")   # patterns may contain \n
  cp "$ROOT/$file" "$WORK/$file"
  n=$(python3 -c 'import sys; print(open(sys.argv[1]).read().count(sys.argv[2]))' "$WORK/$file" "$from")
  if [ "$n" != 1 ]; then echo "SETUP ERROR: '$from' found $n times in $file"; exit 2; fi
  python3 - "$WORK/$file" "$from" "$to" <<'PY'
import sys; p, a, b = sys.argv[1:]; s = open(p).read(); open(p, "w").write(s.replace(a, b, 1))
PY
  if ! (cd "$WORK" && forge build -q >/dev/null 2>&1); then echo "BUILD ERROR (a mutant must compile): $why"; exit 2; fi
  if (cd "$WORK" && forge test -q ${ONLY:+--match-path "$ONLY"} >/dev/null 2>&1); then
    echo "MISSED  $why"; missed=$((missed + 1))
  else
    echo "caught  $why"; caught=$((caught + 1))
  fi
  cp "$ROOT/$file" "$WORK/$file"
done
echo "$caught caught, $missed missed"
[ "$missed" = 0 ]
