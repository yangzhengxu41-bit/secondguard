# SecondGuard — cross-chain stop-loss guardian on Reactive Omni

A stop-loss that fires in about a second, with no bot running.

SecondGuard watches a price feed on **Base Sepolia** from a reactive contract
on **Reactive Lasna**. When the price falls to or below a user's registered
stop price, the reactive contract requests a callback and the vault on Base
Sepolia closes the position automatically — origin event to callback, fully
on-chain.

Built for the **Reactive Omni Buildathon** (track: *Every Second Counts*).

## How it works

```
Base Sepolia (84532)                     Reactive Lasna (5318007)
┌──────────────────┐   PriceUpdated    ┌────────────────────┐
│ MockPriceFeed    │ ────────────────► │ StopLossReactive   │
│ (owner pushes)   │   subscribed      │ react(): price ≤   │
└──────────────────┘                   │ stop → callback    │
┌──────────────────┐   executeStopLoss └────────────────────┘
│ StopLossVault    │ ◄────────────────
│ (AbstractCallback)│  via callback proxy
└──────────────────┘
```

1. A user deposits the risk token into `StopLossVault` and opens a position.
2. The user registers a stop price with `StopLossReactive.registerGuard()`.
3. `MockPriceFeed.pushPrice()` emits `PriceUpdated` on Base Sepolia.
4. The reactive contract receives the log in `react()`, checks every active
   guard, and for each crossed stop calls
   `SYSTEM.requestCallbackV_1_0(...)` targeting the vault.
5. The callback proxy delivers `executeStopLoss(reactive, user)` on Base
   Sepolia; the vault converts the position to the stable token at the feed
   price and emits `StopLossExecuted`.

Security follows the Reactive docs: the callback is guarded by both
`onlyServiceProvider` (caller is the callback proxy) and
`onlyCallbackSender` (injected first argument is our reactive contract).
Guards are one-shot, so a crossed stop can never double-fire. `react()`
never reverts on foreign logs — it falls through, per docs guidance.

## Contracts

| Contract | Chain | Role |
|---|---|---|
| `MockPriceFeed` | Base Sepolia | Price source, emits `PriceUpdated` |
| `StopLossVault` | Base Sepolia | Positions + stop-loss execution (callback) |
| `StopLossReactive` | Reactive Lasna | Guard registry + event reaction + callback requests |
| `MockERC20` | Base Sepolia | Demo risk/stable assets |

Deployed addresses and loop transaction hashes: see `docs/DEPLOYMENTS.md`
(filled after testnet deployment).

## Run the tests

```bash
forge test -vv
```

The test suite simulates the full Reactive loop locally: a mock system
contract is etched at `0x8888…8888`, `react()` is invoked as the system
contract would, and the callback is delivered through a mock proxy. Covers
the happy path, no-fire above the stop, one-shot guards, both authorization
guards, and multi-user independence.

## Deploy (testnet)

Deployment order matters — the vault's authorized callback sender is
immutable, so the reactive contract goes first:

```bash
# 1. Base Sepolia: tokens + feed
forge script script/Deploy.s.sol:DeployOrigin --rpc-url base_sepolia --broadcast
# 2. Lasna: reactive contract (funded with lREACT at deploy)
PRICE_FEED=0x... forge script script/Deploy.s.sol:DeployReactive --rpc-url lasna --broadcast
# 3. Base Sepolia: vault (funded with ETH for callback billing)
REACTIVE=0x... RISK_TOKEN=0x... STABLE_TOKEN=0x... PRICE_FEED=0x... \
  forge script script/Deploy.s.sol:DeployVault --rpc-url base_sepolia --broadcast
# 4. Lasna: wire the vault into the reactive contract
REACTIVE=0x... VAULT=0x... forge script script/Deploy.s.sol:WireVault --rpc-url lasna --broadcast
```

Testnet funds: Base Sepolia ETH from a public faucet; lREACT by sending
Sepolia ETH to the Reactive faucet contract (`0x2afaFD298b23b62760711756088F75B7409f5967`
on Base Sepolia, 1 ETH → 100 lREACT).

## Notes & limits (honest list)

- Demo assets are mocks; a production version would source prices from
  Chainlink or a DEX event stream and exit through a real DEX.
- The guard loop is capped at 64 guards per reactive contract to bound
  `react()` gas; production would shard guards across contracts.
- Prices use 8 decimals; Base Sepolia timers use timestamps, not blocks.

## License

MIT
