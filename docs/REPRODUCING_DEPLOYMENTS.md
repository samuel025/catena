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
| `CatenaPool` (Base Sepolia) | `callbackProxy = 0x476F44b11F5C942c58f4c8E3d0300E5710743585`, `reactive = <CatenaReactive>`, `collateralOnly = false`, `loanPeriod = 40`, `grace = 15` |
| `CatenaPool` (Unichain Sepolia) | `callbackProxy = 0x775c9B990ADe401060B78D0e98684eEf8d2466C1`, `reactive = <CatenaReactive>`, `collateralOnly = false`, `loanPeriod = 40`, `grace = 15` |
| `CatenaPool` (Unichain Sepolia, collateral-only) | same as the Unichain pool with `collateralOnly = true` |
| `CreditLinePool` (Base Sepolia, admitted later) | `callbackProxy = 0x476F44b11F5C942c58f4c8E3d0300E5710743585`, `reactive = <CatenaReactive>`, `term = 40` |

Registry calls on `CatenaReactive`: `addPool(84532, <Base pool>, 4000, true)`, `addPool(1301, <Unichain pool>, 4000, true)`,
then later `addPool(84532, <CreditLinePool>, 2000, true)`. Each `addPool` sends the pool its configuration by callback (starter quota
= share of the tier-0 limit), so pools have no starter argument. `script/deploy.sh` performs the deployment in the required order
(reactive first, then pools, then `addPool`, then funding); `script/add_pool.sh` admits a pool later.
The current addresses are in `deployments.env`, and the values can be read back from each contract (`raisePeriod()`,
`LOAN_PERIOD()`, `GRACE()`, `collateralOnly()`, `_SERVICE_PROVIDER()`, `_CALLBACK_SENDER()`).

## Verify the deployed code yourself (one command)
```
script/verify_build.sh
```
It rebuilds with the recorded settings (`foundry.toml`: solc 0.8.30, cancun, optimizer 200 runs), reads the runtime code of all five
deployed contracts from public RPCs (no key needed), masks the immutable slots on both sides, and compares every other byte,
including the compiler's metadata hash, which commits to the source and settings. Result on the current deployment: all five match
(the reactive contract has 12 immutable slots, each `CatenaPool` 14, `CreditLinePool` 12; the three `CatenaPool` instances share one
masked hash). This is source verification without a block-explorer service: you do not have to trust us, only your own build.

## Runtime code hashes
```
cast codehash <address> --rpc-url <rpc>
```
Current values are listed in the README. Every contract's runtime code embeds immutables, so a raw hash differs from a local
build until those slots are masked (the script above does that). For the pools they include (`_SERVICE_PROVIDER`, `_CALLBACK_SENDER`, `LOAN_PERIOD`, `GRACE`,
`collateralOnly`, so two pools built from the same source have different hashes. To compare by hand:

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
| CatenaReactive (Lasna) | `0x65328e63489EDF4172489e64D602640B9ECdF8EE` | `0xad18bfafbc74f4d9bde3e92b0c0c7ed16772d493feb0c9e971633e3ba67be466` |
| CatenaPool (Base Sepolia) | `0x562A4d5D592F036A0B987c918fAD3Dcc83dA1225` | `0x98ccb012ad033088d61807c35b057ea629b31a9367ad4a7dc1ca6c1e666ed450` |
| CatenaPool (Unichain Sepolia) | `0x387ac471f24b94910b64F21F5bB248ACA8174c14` | `0xd3e3b9d83ae2aa9683ea1268237b476196ef35e18c215e090cae8c50418f120d` |
| CreditLinePool (Base Sepolia) | `0x32c6bdf196CA4c3FAa944b26dD7ffA26aD9F5462` | `0xed8d3ecb9516c41cf6f01554b422cf3cad9706adb2c7427dbf561df039852186` |

The pools differ by hash because immutables (proxy address, reactive sender, timers) are embedded in the
runtime code, so a local build matches only after masking them. This is evidence for a reviewer, not verification. The
earlier deployments are archived in `archive/deployments.v*.env` (v7: fixed two-pool `setPools`; v8: starter quota passed by the
operator; v9: configuration callbacks requested with 100k gas, which Lasna does not relay).
