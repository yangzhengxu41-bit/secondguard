# Reactive Omni Buildathon 参赛方案（SecondGuard）

## 1. 赛事事实（官方源核实，2026-11-26）

来源：Reactive 官方博客《Reactive Omni Buildathon: Thirty Days to Find Out What One Second Buys》（2026-11-04 发布）+ 官方开发文档 dev.reactive.network。DoraHacks 详情页精确截止时刻与 KYC 条款待浏览器直读回执复核（进行中）。

- 周期：2026-11-05 至 2026-12-05；提交截止 **2026-12-06 04:00（UTC+8，DoraHacks 详情页时间线直读确认）**。
- 奖池：$5,500，以 REACT 发放（美元计价）。
  - Every Second Counts：冠军 $2,000 / 亚军 $250
  - Set It and Forget It：冠军 $2,000 / 亚军 $250
  - Reactive Meets AI：冠军 $1,000
- 提交物：公开仓库链接 + 已部署合约地址 + 若干交易哈希（须能看出源事件→回调完整回路）+ 3 分钟内演示视频。
- 评审：Reactive 团队，四项各 1–5 分等权：Execution（真跑通、有链上反应交易与回调，否则不评分）、Integration（反应合约真做事而非贴牌）、Usefulness（解决真实问题）、Craft（代码可读、演示可跑、文档可跟）。
- 硬规则：Every Second Counts 必须走 Lasna 测试网（源/目标链为 Unichain Sepolia 和/或 Base Sepolia）；其余两条可用主网或 Lasna；仓库提交时须公开开源；须活动期间新建（旧代码只能作依赖）；Base Sepolia 定时器用时间戳不用区块数（200ms 出块）。
- 资格：DoraHacks 详情/赛道页直读均未提国籍、地区、年龄、团队人数限制，也未提 KYC 与收款钱包细节（只说以 REACT 发放；平台通用条款未核实，领奖阶段再确认）。Yang 的 DoraHacks 账号 hacker4fc4c82 已备好。

## 2. 选型：Every Second Counts + 跨链止损守卫 SecondGuard

选型理由：
1. 官方博客给 Every Second Counts 的示例想法里明确有 "stop-loss and take-profit orders for DEX positions"，方向与赛道定义天然对齐，Integration 分不愁。
2. 止损是真实 DeFi 刚需（Usefulness），且天然需要"秒级反应"——价格跌破阈值后每慢一秒都多亏一点，正好演示 Omni ~1s 区块 + 即时最终性的价值，官方要求"最强的作品要测全回路延迟"，止损回路延迟可测、可讲。
3. 复杂度可控：一个价格源 + 一个金库 + 一个反应合约，三件套全部测试网（Base Sepolia + Lasna），无真实资金、无外部 DEX 依赖，9 天内可跑通并录演示。比套利（需双池流动性与价差构造）稳得多。
4. 不选 Reactive Meets AI：要求神经网络真进运行回路，9 天内既要合约又要模型，风险高且奖金只有 $1,000。
5. 不选 Set It and Forget It：同为 $2,000/$250，但个人自动化题材同质化严重；止损守卫放这条赛道会浪费"秒级"叙事。

## 3. 方案设计

回路（全测试网，模拟资产，零真实资金）：

```
Base Sepolia (84532)                     Reactive Lasna (5318007)
┌──────────────────┐   PriceUpdated    ┌────────────────────┐
│ MockPriceFeed    │ ────────────────► │ StopLossReactive   │
│ (owner 推价)      │   事件被监听       │ 订阅 PriceUpdated   │
└──────────────────┘                   │ react(): 价 ≤ 止损价 │
┌──────────────────┐   callback        │ → requestCallback   │
│ StopLossVault    │ ◄──────────────── └────────────────────┘
│ (AbstractCallback)│  executeStopLoss
│ 平仓: 风险币→稳定币 │
└──────────────────┘
```

- **MockPriceFeed**（Base Sepolia）：`pushPrice(uint256)` 由 owner 调用，存最新价（8 位小数）并发 `PriceUpdated(uint256 price, uint256 timestamp)`。演示时手动推价模拟行情下跌；生产形态可换 Chainlink/Uniswap TWAP 事件源，接口不变。
- **StopLossVault**（Base Sepolia，继承 AbstractCallback，回调代理 = 官方 Omni Base Sepolia 代理 `0x476F44b11F5C942c58f4c8E3d0300E5710743585`）：用户存入 MockRiskToken 开仓；回调 `executeStopLoss(address reactive, address user)` 双守卫（onlyServiceProvider + onlyCallbackSender）触发平仓：按喂价把风险币兑换为 MockStableToken 记入用户余额，发 `StopLossExecuted(user, amountIn, amountOut, price)`。
- **StopLossReactive**（Lasna，继承 AbstractReactive）：构造时 `SYSTEM.subscribe(84532, feed, topic0(PriceUpdated), IGNORE×3)`；用户调 `registerGuard(stopPrice)` 登记自己的止损价；`react()` 解码价格，逐个检查活跃守卫，跌破即标记触发并 `SYSTEM.requestCallbackV_1_0` 回调金库平仓（每守卫只触发一次，防重复回调烧钱）；记录 `lastPrice/lastReactBlock` 供延迟测量。
- 部署顺序（官方文档定式）：先部署反应合约 → 用其地址部署金库（_CALLBACK_SENDER 不可变）→ owner 调 `setVault` 回填金库地址 → 两边注资（反应合约注 lREACT 付反应交易，金库注 Base Sepolia ETH 付回调）。

## 4. 本地测试计划（forge test，无需联网）

- MockSystemContract 用 `vm.etch` 放到 `0x8888…8888`，记录 subscribe 与 requestCallbackV_1_0 的参数；MockCallbackProxy 充当金库的 service provider。
- 用例：①跌破止损→回调请求参数正确（链/收件人/载荷首参占位）；②未跌破→无回调；③回调落地→仓位关闭、稳定币到账、事件发出；④非系统合约调 react 被拒；⑤非授权反应合约的回调被拒；⑥同一守卫不重复触发；⑦多用户守卫互不干扰。

## 5. 部署与演示（待 Yang 确认后执行，现仅备脚本）

- 部署钱包与领水：Base Sepolia ETH 走公开水龙头；lREACT 往 Base Sepolia 水龙头合约 `0x2afaFD298b23b62760711756088F75B7409f5967` 送 ETH 兑换（1 ETH→100 lREACT，官方文档口径）。用哪个钱包部署须 Yang 拍板（红线：不建钱包、不签名，待确认）。
- 演示回路交易哈希三件套：推价交易（Base Sepolia）→ 反应交易（Lasna reactscan）→ 回调平仓交易（Base Sepolia），加时间戳算全回路延迟。

## 6. 红线与待办

- 不提交 DoraHacks、不签名、不付款、不建钱包；提交前报主对话等 Yang 确认。
- 公开 GitHub 仓库创建需 Yang 侧动作（连接器建仓曾 403、PAT 无建仓权），本地仓库骨架先行，推送待他确认仓库名/账号。
- DoraHacks 页直读回执回来后复核：精确截止、KYC/收款、是否需先报名选赛道。
