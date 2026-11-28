#!/usr/bin/env bash
# Admits a new pool to a running Catena deployment, taking its share from the reserve. Default: the independently
# written CreditLinePool on Base Sepolia, 20% share, trusted. Existing pools and quotas are untouched; wallets the new
# pool has not seen start at its starter quota there and can call requestSync() to receive their current quota.
#   script/add_pool.sh                     # CreditLinePool on Base, 2000 bps, trusted
#   SHARE=1000 TRUSTED=false script/add_pool.sh
set -euo pipefail
cd "$(dirname "$0")/.."
source .env; source deployments.env

BASE_ID=84532
BASE_PROXY=0x476F44b11F5C942c58f4c8E3d0300E5710743585
SHARE=${SHARE:-2000}
TRUSTED=${TRUSTED:-true}
TERM=${TERM_SECONDS:-40}
POOL_FUND=${POOL_FUND:-0.005ether}

reserve=$(cast call "$REACTIVE" "reserveBps()(uint16)" --rpc-url "$LASNA_RPC")
echo "reserve before: $reserve bps; asking for $SHARE"
[ "$SHARE" -le "$reserve" ] || { echo "not enough reserve"; exit 1; }

out=$(forge create src/examples/CreditLinePool.sol:CreditLinePool --broadcast --rpc-url "$BASE_SEPOLIA_RPC" \
  --chain-id $BASE_ID --private-key "$PRIVATE_KEY" --constructor-args "$BASE_PROXY" "$REACTIVE" "$TERM" 2>&1)
POOL_LINE=$(echo "$out" | awk '/Deployed to:/ {print $3}')
[ -n "$POOL_LINE" ] || { echo "deploy failed: $out"; exit 1; }
echo "CreditLinePool: $POOL_LINE (starter 0 until Catena configures it)"

cast send "$BASE_PROXY" "depositTo(address)" "$POOL_LINE" --value "$POOL_FUND" --rpc-url "$BASE_SEPOLIA_RPC" \
  --private-key "$PRIVATE_KEY" >/dev/null
tx=$(cast send "$REACTIVE" "addPool(uint256,address,uint16,bool)" $BASE_ID "$POOL_LINE" "$SHARE" "$TRUSTED" \
  --rpc-url "$LASNA_RPC" --private-key "$PRIVATE_KEY" --json | python3 -I -c "import sys,json;print(json.load(sys.stdin)['transactionHash'])")
echo "admitted: addPool tx $tx"
echo "reserve after: $(cast call "$REACTIVE" "reserveBps()(uint16)" --rpc-url "$LASNA_RPC") bps"
for i in $(seq 1 30); do s=$(cast call "$POOL_LINE" "starterQuota()(uint256)" --rpc-url "$BASE_SEPOLIA_RPC" | awk '{print $1}'); [ "$s" != "0" ] && break; sleep 2; done
echo "configured by Catena: starterQuota = $s"
grep -v '^POOL_LINE=' deployments.env > deployments.env.tmp || true
echo "POOL_LINE=$POOL_LINE" >> deployments.env.tmp && mv deployments.env.tmp deployments.env
echo "saved POOL_LINE to deployments.env"
