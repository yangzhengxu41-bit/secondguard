# 3 分钟演示视频脚本（SecondGuard）

目标：180 秒内让评委看清「源事件 → 反应 → 回调平仓」全回路 + 全回路延迟数字。录屏 + 英文字幕（评委为 Reactive 团队），旁白可中英双语字幕。所有画面均为真实测试网交易，不剪辑造假；等待段落可加速但须标注。

| 时间 | 画面 | 旁白/字幕要点 |
|---|---|---|
| 0:00–0:20 | 标题页 + 架构图（三件套：Base Sepolia 价格源/金库、Lasna 反应合约） | "SecondGuard: a stop-loss that fires in about a second, with no bot running." 问题：止损靠链下机器人盯盘，机器人挂了就没人平仓。 |
| 0:20–0:45 | 终端 `forge test` 全绿 + 合约代码一瞥（subscribe / react / requestCallbackV_1_0） | 反应合约订阅 Base Sepolia 的 PriceUpdated 事件；跌破用户止损价即请求回调。本地全回路模拟 9 个用例全过。 |
| 0:45–1:10 | Base Sepolia 浏览器：用户存入 10 mRISK 开仓；Lasna 上 registerGuard(1800) 交易 | 用户在金库开仓、在 Lasna 登记止损价 $1,800。当前价 $2,000。 |
| 1:10–1:40 | 推价交易 pushPrice(1750) 发出 → 切 Lasna reactscan：反应交易出现 → 切回 Base Sepolia：回调平仓交易、StopLossExecuted 事件 | 价格跌到 $1,750，反应合约自动触发，金库把 10 mRISK 换成 17,500 mUSD。全程无人值守。 |
| 1:40–2:10 | 三个交易哈希并排 + 时间戳差计算（推价区块时间 → 回调区块时间） | 全回路延迟实测 X 秒（以真实数据填）。对比旧版 Reactive ~7s 出块，Omni ~1s。 |
| 2:10–2:40 | 安全面：双守卫代码（onlyServiceProvider + onlyCallbackSender）、守卫只触发一次、失败测试用例 | 伪造回调进不来；同一守卫不重复烧钱；合约欠费即停（可 coverDebt 恢复）。 |
| 2:40–3:00 | 仓库 README + 部署地址汇总页 | 开源仓库、全部合约地址与交易哈希在 README。生产形态：价格源换 Chainlink/DEX 事件，金库换真实 DEX 平仓。 |

录制前检查单：
- [ ] 三个关键交易哈希已备（推价 / 反应 / 回调），浏览器页面预开
- [ ] 延迟数字按真实区块时间戳算，不估算
- [ ] 视频 < 3:00，字幕英文，画面含合约地址可读
- [ ] 导出后先发主对话等 Yang 确认再上传
