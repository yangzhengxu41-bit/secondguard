# Deployments & loop evidence

Status: **deployed and verified on testnets** (2026-11-26). Full loop ran
on-chain: origin event → Lasna react → Base Sepolia callback, position
closed at the stop price.

## Contracts

| Item | Chain | Address |
|---|---|---|
| MockERC20 (mRISK) | Base Sepolia (84532) | `0x068D2b4C8C8b75D4e2aAbF371012388C665D84e2` |
| MockERC20 (mUSD) | Base Sepolia (84532) | `0xF628471b97E6949079d14675B40C5650f23e4C27` |
| MockPriceFeed | Base Sepolia (84532) | `0xBae3B752C89969A8B9783e23Fc4c6aEccf8af937` |
| StopLossReactive | Reactive Lasna (5318007) | `0xaa7547a7fD854987424310Ff4FdC7B08F2303FA7` |
| StopLossVault | Base Sepolia (84532) | `0xFc336E48b476e2C19c0F41c17FFfFBE335101479` |
| Deployer / demo user | both | `0x6D9eE0578CfE2CFCa3D6CF75cAAA60Dc5dd017dA` |

Deployment transactions:
- StopLossReactive (Lasna): `0x30af60293d872ca3235c5998befe8bde913bb257ebe8903480939ee77d9bbcfc`
- StopLossVault (Base Sepolia): `0x0273e091efb097bcd38ccb31788a7abd2136f166de861492a108ff7f3619ed66`

## Verified loop (2026-11-26)

Setup: demo user deposited 10 mRISK into the vault and registered a guard
with stop price $1,800 on Lasna
(`registerGuard` tx `0x8ea09aa84a8a65992bca56450faa2460b0043e8443e91718c9358f078b5553ae`).
A first push to $2,000 was observed by the reactive contract without
firing (guard stayed active). Then:

| Step | Chain | Tx | Block |
|---|---|---|---|
| Origin event: `pushPrice($1,750)` | Base Sepolia | `0x97591b3d6a362c85c07a0131dcfbd4bdbdd0052f2ec03a5a46d357bc222b89ed` | 63883088 |
| Reactive tx: `react()` → `GuardTriggered` + `requestCallbackV_1_0` | Reactive Lasna | `0x64e3e4fab13bca965eac9168469e54ba26441ac2c2cc010d5bec91bdeb6d188d` | 9298777 |
| Callback: `executeStopLoss` → `StopLossExecuted` | Base Sepolia | `0x66ff273478326b695e65bac87bece22bbe947345de27b805607b4dd345af0bd6` | 63883097 |

**Full-loop latency: 2 seconds** (origin block timestamp 1795698486 →
callback block timestamp 1795698488, Base Sepolia block times).

Result on-chain: position closed (10 mRISK → 17,500 mUSD credited at
$1,750), guard auto-deactivated (one-shot), `reactions() == 2`.

Explorers: Base Sepolia https://sepolia.basescan.org · Lasna
https://lasna.reactscan.net
