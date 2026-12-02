# Integrating a lending pool with Catena

A pool keeps its own lending rules (collateral, terms, interest). To use Catena it inherits one contract, reports three
kinds of loan event, and reads one limit. `src/examples/CreditLinePool.sol` is a complete second integration, written
independently of `CatenaPool`, and is live on Base Sepolia.

## 1. Inherit the kit
```solidity
import { CatenaCredit } from "catena/src/CatenaCredit.sol";

contract MyPool is CatenaCredit {
    constructor(IPayable callbackProxy, address catenaReactive)
        CatenaCredit(callbackProxy, catenaReactive) {}
}
```
- `callbackProxy`: the Reactive callback proxy on your chain (Base Sepolia `0x476F44b11F5C942c58f4c8E3d0300E5710743585`,
  Unichain Sepolia `0x775c9B990ADe401060B78D0e98684eEf8d2466C1`).
- `catenaReactive`: the Catena reactive contract on Lasna. Only it, through the proxy, can set quotas.
- There is no starter argument. On admission Catena sends the pool its configuration by callback: the starter quota (the
  pool's share of the tier-0 limit, so starter credit across all pools never exceeds tier 0) and a pause flag. Until then
  the pool offers no unsecured credit.

## 2. Report loan events and read the limit
| When | Call |
|---|---|
| A borrower draws a loan | `_reportBorrowed(borrower, amount, dueAt)` |
| A borrower repays | `_reportRepaid(borrower, amount, late)` |
| A loan defaults | `_reportDefault(borrower)`: also blocks unsecured credit here at once, without waiting for a callback |
| Deciding how much to lend without collateral | `unsecuredLimit(borrower)` |

The kit also gives borrowers `requestSync()`, which asks Catena to resend their current quota (for a pool that joined
late, or missed a callback).

## 3. Get admitted
The Catena operator checks the pool (that it reports honestly), then calls
`addPool(chainId, pool, shareBps, trusted)` on Lasna (`script/add_pool.sh`). Fund the pool's callbacks with the proxy's
`depositTo(pool)`.

## Safety rules, and why
| Rule | Why | Where |
|---|---|---|
| Admission is curated | Pool events are trusted input: a pool that emits false repayments could raise a wallet's credit on every chain | `addPool` is owner-only |
| A pool is either a **credit source** or **consumer only** | A new or unproven integration can lend against Catena limits without being able to change anyone's record | `trusted` flag, `setTrusted` |
| Shares come only from the unallocated reserve, and never return | Installed quotas never have to shrink when a pool joins, so total credit across pools stays within the wallet's tier limit at every moment. A removed pool may still hold quotas it was sent, so its share is not reissued | `allocatedBps`, `reserveBps` |
| Catena sets the starter quota (share × tier-0 limit) by callback | No pool can add a full starter limit for wallets with no history, and no operator can misconfigure it | `addPool` → `configure` |
| Removal pauses the pool | A removed pool stops all unsecured lending at once, whatever quotas it was sent; configurations are versioned, so an older one can never un-pause it | `removePool` → `configure`, `resendConfig` |
| At most 12 pools, removed ones included | Every scoring calls back every active pool: about 390k gas of contract code plus about 28k per callback, so 12 stay well under the 900k reactive limit | `MAX_POOLS` |
| Every callback asks for 300k gas | Observed on Lasna: a callback requested with 100k gas is silently not relayed | `CALLBACK_GAS`, `CONFIG_GAS` |
| A removed pool is unsubscribed and gets no more quota callbacks | The answer to a spamming or misbehaving integration: the reactive contract pays for every event it is sent, even ones it ignores | `removePool` |
| Sync is rate-limited on both sides | Per borrower and per pool in the kit (one per 10 minutes, at most 30 per pool per hour, which also bounds many fresh wallets), and per borrower per pool on Lasna, in case a pool skips the kit's limits | `requestSync`, `_sync` |
| A sync never changes a record | It only resends the current quota with the current version, so it can repair a missed callback but never roll anything back | `_sync` |

All of these are covered by `test/Registry.t.sol`, by the stateful invariants in `test/Invariant.t.sol` (pools join and
leave mid-run, and installed credit across pools must stay within the tier limit), and by `script/mutation_check.sh`.

## Limits and roadmap
- **Sybil resistance (planned).** Identity is per address today, so a defaulter can start over at the starter quota. Plan: a
  `verified` flag in the passport, set by the Reactive contract from onchain proof-of-humanity attestation events (issued or
  revoked), with the starter quota paid only to verified wallets; then key defaults to a unique-human identifier so a default
  follows the person across wallets. Costs: extra event subscriptions on the reactive contract (watch the 900k gas cap and
  the 12-pool limit); the attestation provider must exist on the chains in use (on testnets a mock registry with the same
  interface would stand in); attestation scores raise the cost of an attack but do not make it impossible; linking wallets to
  an identity has privacy and UX costs.
- **Fixed shares.** Rebalancing between existing pools would need a coordinated update: propose a new allocation version,
  send it to every pool, activate it only after each pool confirms, and keep pools that miss it restricted until they
  sync. Pushing the tier instead of the quota would make each update one callback per pool rather than one per wallet.
- **Cost per pool.** Every scoring sends a callback to every active pool, which is why admission is capped at 12. Sending
  raises only to pools a wallet uses, and cuts to all, would lift that cap.
- **Rehabilitation.** A default is permanent today (`defaulted` is never cleared). A future owner-gated path could clear it after N on-time repayments on a clean wallet.
- **Trust levels.** Today a source is trusted or not. Per-source limits or independent verification of reported
  repayments would let the registry open up beyond curated admission.
- **Event spam.** Any pool event costs the reactive contract gas. Borrow and repay spam from many fresh wallets is bounded
  only by the pool's own rules; a pool-side fee or rate limit is the integration's responsibility today.
