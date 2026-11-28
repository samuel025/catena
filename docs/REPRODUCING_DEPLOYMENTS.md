# Reproducing the deployments

This is **reproducibility evidence, not source verification**. Contract source verification on Reactscan and Sourcify was
attempted and is blocked (see the last section). Nothing here should be read as "verified".

## Toolchain
| Item | Value |
|---|---|
| Compiler | `solc 0.8.30` (`solc_version` in `foundry.toml`) |
| EVM version | `cancun` |
| Optimizer | enabled, 200 runs |
| Build tool | `forge 1.2.3-stable` |
| Dependencies | `reactive-lib-omni` at commit `3ade0dcf1d27e67e5783ef807e73a1b9e0c0cce8` (submodule), `forge-std` (test only) |

```
git clone --recurse-submodules https://github.com/samuel025/catena && cd catena
forge install foundry-rs/forge-std
forge build --build-info
```

## Constructor arguments
| Contract | Arguments |
|---|---|
| `CatenaReactive` | `raisePeriod = 15` |
| `CatenaPool` (Base Sepolia) | `callbackProxy = 0x476F44b11F5C942c58f4c8E3d0300E5710743585`, `reactive = <CatenaReactive>`, `collateralOnly = false`, `loanPeriod = 40`, `grace = 15`, `starterQuota = 1.6e18` (`starterFor(4000)`) |
| `CatenaPool` (Unichain Sepolia) | `callbackProxy = 0x775c9B990ADe401060B78D0e98684eEf8d2466C1`, `reactive = <CatenaReactive>`, `collateralOnly = false`, `loanPeriod = 40`, `grace = 15`, `starterQuota = 1.6e18` |
| `CatenaPool` (Unichain Sepolia, collateral-only) | same as the Unichain pool with `collateralOnly = true`, `starterQuota = 0` |
| `CreditLinePool` (Base Sepolia, admitted later) | `callbackProxy = 0x476F44b11F5C942c58f4c8E3d0300E5710743585`, `reactive = <CatenaReactive>`, `term = 40`, `starterQuota = 0.8e18` (`starterFor(2000)`) |

Registry calls on `CatenaReactive`: `addPool(84532, <Base pool>, 4000, true)`, `addPool(1301, <Unichain pool>, 4000, true)`,
then later `addPool(84532, <CreditLinePool>, 2000, true)`. `script/deploy.sh` performs the deployment in the required order
(reactive first, then pools, then `addPool`, then funding); `script/add_pool.sh` admits a pool later.
The current addresses are in `deployments.env`, and the values can be read back from each contract (`raisePeriod()`,
`LOAN_PERIOD()`, `GRACE()`, `collateralOnly()`, `_SERVICE_PROVIDER()`, `_CALLBACK_SENDER()`).

## Runtime code hashes
```
cast codehash <address> --rpc-url <rpc>
```
Current values are listed in the README. The reactive contract's hash is stable across deployments because it has no immutables
that differ. Each pool's runtime code embeds immutables (`_SERVICE_PROVIDER`, `_CALLBACK_SENDER`, `LOAN_PERIOD`, `GRACE`,
`collateralOnly`), so two pools built from the same source have different hashes. To compare with a local build:

1. `forge build` and take `deployedBytecode.object` from `out/CatenaPool.sol/CatenaPool.json`.
2. Take the `immutableReferences` from the same artifact, which list the byte offsets of every immutable.
3. Zero those 32-byte ranges in both the local bytecode and the on-chain code (`cast code <address>`), then hash both.

## What was tried for verification
- **Sourcify** (`https://sourcify.dev/server/v2/verify/5318007/<address>`): the compile worker fails with "Failed fetching solc"
  for versions 0.8.29 and 0.8.30. The Omni library requires `^0.8.29`, so a lower compiler is not an option. This looks like a
  service-side problem, not a source mismatch, but we have not been able to confirm that with the Sourcify team.
- **Reactscan**: no verification API was found. Blockscout-style endpoints returned 404.
- **Next step if time allows**: ask the Reactive team whether they have a manual verification route.

## On-chain runtime code hashes (`cast codehash`)
| Contract | Address | Code hash |
|---|---|---|
| CatenaReactive (Lasna) | `0xd5CbF44a663D8aa2fD787bf9996119E66C2F6114` | `0x073175dc388bd75dc5c17bc4f60277af74630607c6029776af13a47cb679e867` |
| CatenaPool (Base Sepolia) | `0x97D9fF6fdC9446A4eE582F7bFce45847990ab8D5` | `0xd7b8542d8fd285c10b6382c8c9477c7485f10a0becaaf00d346ea1d4ccd9fd96` |
| CatenaPool (Unichain Sepolia) | `0x94B90b811A67d8DB931c97581164CDbE9763c707` | `0xa941951ca3d2b5d6b7d0e5a4f71c01009c1c8afef17f2207f80b883954bc95e5` |
| CreditLinePool (Base Sepolia) | `0x9E17A290bCFbd1Aedd0AfAF096d085745d160E27` | `0x0d5d3720c378da35df5d6b97245fdb1fae6d1ddd4d3367eb210badfdd8a0d7df` |

The pools differ by hash because immutables (proxy address, reactive sender, timers, starter quota) are embedded in the
runtime code, so a local build matches only after masking them. This is evidence for a reviewer, not verification. The
previous deployment (fixed two-pool `setPools`, before the registry) is archived in `deployments.v7-before-registry.env`.
