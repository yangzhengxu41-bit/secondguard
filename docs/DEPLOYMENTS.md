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

## Demo video run (2026-11-26)

Second live loop, recorded for `docs/demo.mp4` (125.9s, English narration +
subtitles). Setup: reactive contract topped up with 0.06 lREACT
(tx `0x800d71f0cf754d587b0aa0b4f8c101343727212d1bf8002f60ca71e789668262`),
demo user opened a fresh 5 mRISK position
(mint `0xc23b26eb0a36892e7cf3157613326b2f44169079fba3028967c252f48a1f38cc`,
approve `0x2b9c87f3ebac9ef890625a0634725a01e35211ccb80e61e8cb374547b7c68ab6`,
openPosition `0x8e1fd152bd2e11e3cd8bab4ee9c46f8a6a0000da1e0d17cb71cc6eb286119748`)
and re-registered the guard with stop price $1,700 on Lasna
(`registerGuard` tx `0x20a1a6b7b3be18e6702922edd26fe67ad6ff0750e8a9601e604d1ee66e96a6bd`,
block 9298972). Feed was at $1,750 (above stop). Then:

| Step | Chain | Tx | Block |
|---|---|---|---|
| Origin event: `pushPrice($1,650)` | Base Sepolia | `0x7233ea965cf79e848a17f83a94964008951ec25517c08ce8d6fe8467a87fc221` | 63884196 |
| Reactive tx: `react()` → `GuardTriggered` + `requestCallbackV_1_0` | Reactive Lasna | `0x49c3f1b1080f112154405e1c818af2ceca0b4063a1f46f726a5445c98c0b3a72` | 9298978 |
| Callback: `executeStopLoss` → `StopLossExecuted` | Base Sepolia | `0xb591278c9211f356af8d338c5afc2bff195fdefc2096c1418543a5e90b6600e5` | 63884203 |

**Full-loop latency: 1 second** (origin block timestamp 1795698708 →
callback block timestamp 1795698709, Base Sepolia block times; 7 blocks
apart at 200ms block time).

Result on-chain: position closed (5 mRISK → 8,250 mUSD credited at $1,650;
`stableBalance` 17,500 → 25,750 mUSD), guard auto-deactivated (one-shot),
`reactions() == 3`, `lastReactBlock == 9298978`. All three receipts verified
`status=1` (origin → price feed, react → system contract
`0x8888888888888888888888888888888888888888`, callback → callback proxy
`0x476F44b11F5C942c58f4c8E3d0300E5710743585`).
