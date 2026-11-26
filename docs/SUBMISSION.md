# DoraHacks submission package — SecondGuard (Reactive Omni Buildathon)

Status: **submitted 2026-11-26, under review** — BUIDL https://dorahacks.io/build/52026 · video https://youtu.be/L6ylCW9uASA (unlisted). Yang confirmed the video and approved submission; video hosted on YouTube per his choice (option A).
Deadline: 2026-12-06 04:00 (UTC+8), DoraHacks detail page.
Submitter account: hacker4fc4c82 (Yang).

## Fields

**Project name:** SecondGuard

**Track:** Every Second Counts

**Tagline (short intro):**
A cross-chain stop-loss guardian that fires in about a second — no bot
running, no server to babysit. Price event on Base Sepolia → reactive
contract on Lasna → callback closes the position.

**Repository (public):**
https://github.com/yangzhengxu41-bit/secondguard

**Demo video:** docs/demo.mp4 (125.9s, 1920×1080, English narration +
burned-in subtitles; demo.srt alongside). File ready at
~/workspace/reactive-omni/secondguard/docs/demo.mp4 — upload or link per
the form's requirement (to confirm from form inspection).

**Description (English, paste-ready):**

## The problem
Stop-losses in DeFi usually depend on off-chain keeper bots: someone has
to run a server that watches prices and sends the exit transaction. If
the bot is down, rate-limited, or out of gas, the stop never fires — and
in a fast market every second of delay is money.

## What SecondGuard does
SecondGuard moves the trigger on-chain. A user deposits a risk asset
into StopLossVault on Base Sepolia and registers a stop price with
StopLossReactive on Reactive Lasna. The reactive contract subscribes to
PriceUpdated events from the price feed on Base Sepolia. The moment a
price at or below the user's stop is observed, the reactive contract
requests a callback, and the vault closes the position into the stable
asset at the feed price — fully on-chain, no keeper, no server.

## How it works
- MockPriceFeed (Base Sepolia) emits PriceUpdated(price, timestamp).
- StopLossReactive (Lasna) subscribes via the Omni system contract
  (0x8888…8888), react() is guarded by onlySystem, guards are one-shot
  (a fired guard deactivates itself so it can never double-spend).
- On trigger it calls requestCallbackV_1_0 targeting StopLossVault
  (Base Sepolia), payload executeStopLoss(address,address) with the
  address(0) placeholder the proxy overwrites.
- StopLossVault authenticates callbacks with both onlyServiceProvider
  and onlyCallbackSender, then converts the position at the feed price.
- Contracts are funded for their own gas (lREACT on Lasna, ETH on Base
  Sepolia) with coverDebt() for top-ups.

## Measured latency (full loop, on-chain)
Two live runs on testnets, origin block timestamp → callback block
timestamp on Base Sepolia:
- Run 1: stop $1,800, price pushed to $1,750 → **2 seconds**
  (blocks 63883088 → 63883097)
- Run 2 (recorded in the demo video): stop $1,700, price pushed to
  $1,650 → **1 second** (blocks 63884196 → 63884203)

## Contracts
- StopLossReactive (Reactive Lasna, 5318007):
  0xaa7547a7fD854987424310Ff4FdC7B08F2303FA7
- StopLossVault (Base Sepolia, 84532):
  0xFc336E48b476e2C19c0F41c17FFfFBE335101479
- MockPriceFeed (Base Sepolia):
  0xBae3B752C89969A8B9783e23Fc4c6aEccf8af937
- MockERC20 mRISK: 0x068D2b4C8C8b75D4e2aAbF371012388C665D84e2
- MockERC20 mUSD: 0xF628471b97E6949079d14675B40C5650f23e4C27

## Transaction evidence
Run 1:
- Origin event (pushPrice $1,750):
  0x97591b3d6a362c85c07a0131dcfbd4bdbdd0052f2ec03a5a46d357bc222b89ed
- Reactive tx (Lasna):
  0x64e3e4fab13bca965eac9168469e54ba26441ac2c2cc010d5bec91bdeb6d188d
- Callback (executeStopLoss):
  0x66ff273478326b695e65bac87bece22bbe947345de27b805607b4dd345af0bd6

Run 2 (demo video):
- Origin event (pushPrice $1,650):
  0x7233ea965cf79e848a17f83a94964008951ec25517c08ce8d6fe8467a87fc221
- Reactive tx (Lasna):
  0x49c3f1b1080f112154405e1c818af2ceca0b4063a1f46f726a5445c98c0b3a72
- Callback:
  0xb591278c9211f356af8d338c5afc2bff195fdefc2096c1418543a5e90b6600e5

Full hashes, blocks and timestamps: docs/DEPLOYMENTS.md in the repo.

## Production path
Swap MockPriceFeed for a Chainlink adapter or DEX TWAP watcher emitting
the same event shape; swap the vault's internal conversion for a real
DEX swap. The reactive logic doesn't change.

**Team:** Yang (DoraHacks hacker4fc4c82) — solo.

**Wallet / payout:** not stated on the hackathon pages (prizes paid in
REACT; receiving details not specified — fill per form if asked; Yang
decides the receiving wallet at that point).

## Pre-submit checklist
- [x] Yang confirms video + this text
- [x] Form fields confirmed from live form
- [x] Video uploaded to YouTube (unlisted) and linked
- [x] Track = Every Second Counts
- [x] Submitted; BUIDL URL recorded, receipt reported to main chat
