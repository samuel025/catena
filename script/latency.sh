#!/usr/bin/env bash
# Measures origin event -> reactive tx -> destination callbacks, from chain block timestamps (1 s resolution).
# Usage: script/latency.sh [rounds] [csv_out]   Costs about 0.06 lREACT per round (estimate: the borrow and the repay each trigger one reactive transaction at about 0.03).
# A round that fails (timeout, missing log) is recorded as FAILED and counted in the summary, never dropped.
set -uo pipefail; cd "$(dirname "$0")/.."
script/check_funds.sh --require >/dev/null || { script/check_funds.sh --require; exit 1; }
set -a; source .env; source deployments.env; set +a; source script/lib.sh
SYS=0x8888888888888888888888888888888888888888
ROUNDS=${1:-4}; CSV=${2:-/dev/stdout}; AMT=1000000000000000000
new_wallet LAT
TOPIC="0x000000000000000000000000$(echo ${REACTIVE#0x} | tr 'A-F' 'a-f')"
CBREQ=0xef94dbc611c4b95bf4b8ba34b413972180c2faf26fbb480befacedd83e07b133
QSET=$(cast keccak "QuotaSet(address,uint256,uint64)")
ts() { cast block "$2" --rpc-url "$1" -f timestamp; }
logs() { # rpc json-filter -> first blockNumber (decimal) of matching log, else empty
  cast rpc eth_getLogs "$2" --rpc-url "$1" | python3 -I -c 'import json,sys; d=json.load(sys.stdin); print(int(d[0]["blockNumber"],16) if d else "")'
}
hex() { printf '0x%x' "$1"; }

round() { # prints "repay_tx,origin_to_reactive,reactive_to_base,reactive_to_unichain,total_base,total_unichain" or returns 1
  local v0 H0 UH0 J RB TX T_O LB T_R BH BTO BB UB T_B T_U
  cast send "$POOL_BASE" 'borrow(uint256)' $AMT --rpc-url "$BASE_SEPOLIA_RPC" --private-key "$LAT_KEY" >/dev/null || return 1
  sleep 6   # let the Borrowed react settle so it cannot be mistaken for the Repaid one
  v0=$(version_of "$BASE_SEPOLIA_RPC" "$POOL_BASE" "$LAT_ADDR") || return 1
  H0=$(cast block-number --rpc-url "$LASNA_RPC") || return 1; UH0=$(cast block-number --rpc-url "$UNICHAIN_SEPOLIA_RPC") || return 1
  J=$(cast send "$POOL_BASE" 'repay(uint256)' $AMT --rpc-url "$BASE_SEPOLIA_RPC" --private-key "$LAT_KEY" --json) || return 1
  RB=$(echo "$J" | python3 -I -c 'import json,sys; print(int(json.load(sys.stdin)["blockNumber"],16))') || return 1
  TX=$(echo "$J" | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["transactionHash"])') || return 1
  wait_version "$BASE_SEPOLIA_RPC" "$POOL_BASE" "$LAT_ADDR" $((v0+1)) >/dev/null || return 1
  wait_version "$UNICHAIN_SEPOLIA_RPC" "$POOL_UNI" "$LAT_ADDR" $((v0+1)) >/dev/null || return 1
  T_O=$(ts "$BASE_SEPOLIA_RPC" "$RB") || return 1
  LB=$(logs "$LASNA_RPC" "{\"address\":\"$SYS\",\"fromBlock\":\"$(hex $((H0-5)))\",\"toBlock\":\"latest\",\"topics\":[\"$CBREQ\",null,\"$TOPIC\"]}") || return 1
  [ -n "$LB" ] || return 1
  T_R=$(ts "$LASNA_RPC" "$LB") || return 1
  BH=$(cast block-number --rpc-url "$BASE_SEPOLIA_RPC") || return 1; BTO=$(( RB+190 < BH ? RB+190 : BH ))   # public RPC: max 200-block range
  BB=$(logs "$BASE_SEPOLIA_RPC" "{\"address\":\"$POOL_BASE\",\"fromBlock\":\"$(hex $RB)\",\"toBlock\":\"$(hex $BTO)\",\"topics\":[\"$QSET\"]}") || return 1
  UB=$(logs "$UNICHAIN_SEPOLIA_RPC" "{\"address\":\"$POOL_UNI\",\"fromBlock\":\"$(hex $UH0)\",\"toBlock\":\"latest\",\"topics\":[\"$QSET\"]}") || return 1
  [ -n "$BB" ] && [ -n "$UB" ] || return 1
  T_B=$(ts "$BASE_SEPOLIA_RPC" "$BB") || return 1; T_U=$(ts "$UNICHAIN_SEPOLIA_RPC" "$UB") || return 1
  echo "$TX,$((T_R-T_O)),$((T_B-T_R)),$((T_U-T_R)),$((T_B-T_O)),$((T_U-T_O))"
}

echo "# timestamps have 1 s resolution and the chains' clocks differ, so a column can read about 1 s off; wallet $LAT_ADDR" >&2
echo "round,repay_tx,origin_to_reactive_s,reactive_to_base_cb_s,reactive_to_unichain_cb_s,total_to_base_s,total_to_unichain_s,status" > "$CSV"
for i in $(seq 1 "$ROUNDS"); do
  if row=$(round); then echo "$i,$row,ok" >> "$CSV"; echo "round $i ok: $row" >&2
  else echo "$i,,,,,,,FAILED" >> "$CSV"; echo "round $i FAILED" >&2; fi
done
