<p align="center">
  <img src="docs/hero.svg" alt="HyperExchange — virtual trading learning platform" width="100%">
</p>

# HyperExchange

A **virtual trading learning platform** for beginners. Built with SwiftUI, targeting
zero-experience users who want to learn trading with virtual money against real market
data from [Hyperliquid](https://app.hyperliquid.xyz/trade).

> No real money. No wallet. No risk. Just learning.

> **维护约定 / Maintenance rule:** 每次新的 plan、改动、更新都要更新本 README —
> 见底部 [Changelog](#changelog)。This README is the source of truth for architecture,
> roadmap, and decisions. Keep it current with every change.

---

## Status

|                 |                                                                                                                                                                                         |
| --------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Stage           | **HyperExchange education app** — virtual trading learning on live Hyperliquid market data                                                                                       |
| Build           | ✅`iphonesimulator26.5` (iPhone 17) BUILD SUCCEEDED — zero errors, zero warnings in `xcodebuild ...                                                                                  |
| Tests           | ✅ App unit tests:**45 passed** via `xcodebuild test`; secp256k1 package: 1 passed via `swift test --package-path ThirdParty/HLsecp256k1`                                     |
| Live data       | ✅ Markets reads real mainnet perp + spot metadata and WebSocket`allMids`; detail streams book/trades/candles; Trade tab embeds Lightweight Charts K-line                             |
| Learning        | ✅**28 lessons across 5 tracks** (入门/合约/风险/策略/心理) · **31 guided tasks** · **37 badges** · **70 glossary terms** · onboarding · interactive demos |
| Virtual trading | ✅`VirtualTradingEngine` — market/limit orders, leverage & cross/isolated margin, SL/TP triggers, liquidation checks, funding-rate accrual; positions/PnL reflected in Portfolio     |
| Trade journal   | ✅ 4th Portfolio tab ·`TradeJournalStore` · `tradeJournalEntry` task metric                                                                                                       |
| Account         | 🚧 Manual read-only address + account summary/positions/orders/fills across selected network                                                                                            |
| Trading         | 🚧 High-density native trade screen + live depth + local secp256k1 digest signing; real writes remain gated to Testnet until live QA                                                    |
| WalletConnect   | 🚧 Reown`WalletConnect` SDK product linked; pairing/session/signature request code path wired; Project ID config + live wallet QA still pending                                       |

---

## 完成情况盘点 / Completion status (2026-06-20, code-verified)

这是一次以**当前代码实际状态**为准的盘点(34 个 Swift 文件、约 10.1k 行;`xcodebuild` +
`swift test` 实测)。结论:**看盘与只读账户基本可用,签名底座已打通并通过官方向量校验,
但"真实可用的交易闭环"还差最后一公里,且工程化/安全收尾尚未做。**

### ✅ 已完成且已验证

- **看盘 (Phase 1)** — Markets 实时列表、CoinDetail(K线/订单簿/成交)、WebSocket
  重连+指数退避(上限 30s)+心跳。perp + spot universe 均接入。
- **只读账户 (Phase 2)** — 手动地址 → `clearinghouseState` → 权益/仓位/未成交/成交,
  并由 `clearinghouseState`/`openOrders`/`userFills` 的 WS snapshot 驱动刷新。
- **签名底座 (Phase 3 核心难点)** — vendored `libsecp256k1` 本地包;有序 msgpack +
  Keccak-256 action hash + phantom-agent + EIP-712 `Agent` digest(`Exchange`/chainId 1337)。
  **`swift test` 实测通过**(已知 Hyperliquid digest → 精确 `{r,s,v}`,recoveryID=0)。
- **下单链路已接通(主网+测试网)** — `TradeViewModel.submit → ExchangeService.placeOrders → biometric gate → signer.sign`;门禁为 `agentReady + 票据有效`,所有签名请求先经 Face ID/Touch ID 确认。
- **Agent 授权安全入口(测试网)** — Settings 已移除"已授权"本地假激活;现在按官方 Python
  SDK 的 `approveAgent` user-signed action 生成 EIP-712 typed data,粘贴主钱包 `{r,s,v}` 后
  真实 POST `/exchange`,只有返回 `ok` 才把 pending agent key 激活进 Keychain。WalletConnect
  已有配置/请求模型底座,Reown SDK 已链接,Settings 已接真实 pairing/session 和签名提交入口;
  仍需配置 Project ID 并做兼容钱包 live QA。
- **WS 重连快照补齐** — WebSocket 重连后会通知消费端;Markets、Trade book、CoinDetail、
  Portfolio 会各自拉 REST 快照纠正断线期间可能丢失的增量。
- **构建** — `iphonesimulator26.5` / iPhone 17 **BUILD SUCCEEDED**。

### ⚠️ 与文档不符 / 已更正(本次实测发现)

- 旧 changelog 记"secp256k1 包测试 hang、非通过项" → **现已实测通过**(0.008s)。
- Status 写"zero warnings",此前实际有 1 条编译告警:
  `InfoService.swift:103 spotDisplayName(...) main actor-isolated` —— **已消除**。

### ❌ 尚未完成(按重要性排序)

1. **主网交易被硬关闭** — `TradeViewModel` 把下单 `guard environment == .testnet`,
   主网永远走不到提交。需先做完 testnet QA 再有意识地放开主网(带二次确认)。
2. **WalletConnect 仍缺 live QA / Project ID** — `approveAgent` 已有 Testnet 外部签名提交闭环,
   且已建模 `eth_signTypedData_v4` WalletConnect 请求和配置状态;Reown `WalletConnect`
   SDK product 已链接,Settings 已接 pairing URI、session 状态、签名请求和签名后提交
   `approveAgent`;但 `HL_WALLETCONNECT_PROJECT_ID` 仍为空,还没有用真实兼容钱包跑通 live QA。
3. **写入缺 live QA** — 下单、撤单、改单、平仓 UI 已接真实 Testnet action,但尚未跑
   testnet live QA 和官方 Web 对账。
4. **订单能力仍需 live QA** — 票据已有 限价 + 市价(IOC) + TP/SL 触发市价减仓单;`updateLeverage`
   和 `updateIsolatedMargin` 已接入 Trade 票据 UI、服务层和单测;Trade 票据会读取真实
   `clearinghouseState.withdrawable` 与当前交易对仓位。保证金/强平估算已按官方
   `meta.marginTables` 与 `clearinghouseState` 接入本地模型,但仍需用真实账户和官方 Web 对账;
   TP/SL/leverage/isolated-margin testnet 实盘 QA 仍未完成。
5. **工程化收尾** — 本次已补 `.gitignore`(此前缺失);源码大量未提交;`ThirdParty/.build`(206M)
   已被 ignore,不应入库。
6. **Phase 4/5 仅部分启动** — scheduleCancel 计划全撤保护已接入;现货下单、划转/提现、TWAP、
   Vault、HyperEVM;通知/Widget/无障碍/上架素材仍未完成。

---

## HyperExchange 学习系统 / Learning system

App's center of gravity is the **学习 (Learn)** tab — a complete curriculum + practice loop
that turns real Hyperliquid market data into a zero-risk trading classroom. All pieces are
on `@MainActor` `ObservableObject` stores registered as `@EnvironmentObject` in
`HyperliquidApp` and shared across tabs.

### 课程 / Curriculum (`LearnCurriculum.swift`, 28 lessons)

Five tracks, each with its own brand color (matching the hero above):

| Track                   | Color              | Lessons | Theme                                                       |
| ----------------------- | ------------------ | ------- | ----------------------------------------------------------- |
| 入门基础`.basics`     | `#00D4AA` mint   | 4       | 现货 / 订单簿 / TradFi 标签 / 撮合机制                      |
| 合约进阶`.perps`      | `#3B82F6` blue   | 6       | 永续合约 / 多空 / 资金费率 / 标记价 / 永续 vs 交割          |
| 风险管控`.risk`       | `#EF4444` red    | 8       | 保证金 / 杠杆 / 强平 / 仓位管理 / 风险收益比 / 全仓 vs 逐仓 |
| 实战策略`.strategy`   | `#F59E0B` amber  | 6       | 限价 vs 市价 / 盈亏 / 止损 / 止盈 / 完整交易计划            |
| 交易心理`.psychology` | `#8B5CF6` violet | 4       | FOMO / 纪律 / 复盘习惯                                      |

Each `LearnLesson` carries `sections` (含 `callout` / `analogy` / 交互式 `InteractiveDemo`),
`quiz`, related `tab` for "去练一练" deep-link, `taskIDs`, `termIDs`, and `difficulty`
(beginner / intermediate / advanced). Lessons with `InteractiveDemo` render
`LeverageSliderDemo` (`leverageSlider`) or `RiskRewardDemo` (`riskRewardCalculator`)
inline so the user manipulates leverage / R-R right inside the lesson.

### 引导式任务 / Guided tasks (`GuidedTaskStore.swift`, 31 tasks)

`GuidedTask` declares `requirements: [TaskRequirement]` — each is a `metric` / `target` /
`comparison` triple. The store binds to `VirtualTradingEngine` via `bindEngine(engine)` in
`RootView.onAppear` and computes UI-driven metrics live:

- Trade-derived: `tradeCount`, `marketOrderCount`, `limitOrderCount`, `shortTradeCount`,
  `leverageMin`, `riskRewardRatioMin`, `stopLossSetCount`, `takeProfitSetCount`,
  `avoidLiquidationStreak`, `bothMarginModesUsed`, `usedMarginModeCross`,
  `usedMarginModeIsolated`.
- Learning-derived: `consecutiveStudyDays`, `readTermIDs`, `quizScore` (per-lesson),
  `tradeJournalEntry`.

Each lesson's quiz records per-topic accuracy and feeds the lesson-quiz-metric mapping
(`perps-funding` → `fundingQuizCorrect`, `risk-position` → `positionQuizCorrect`,
`risk-riskreward` → `expectancyQuizCorrect`, `psychology-fomo` → `fomoQuizCorrect`).

### 徽章 / Badges (`BadgeStore.swift` + `BadgeContent.swift`, 37 badges)

`Badge` categories: learning / trading / risk / mastery / special; tiers: 铜 / 银 / 金 / 钻.
`UnlockCondition` enum covers `lessonsCompleted`, `tradesCompleted`, `winRatePercent`,
`avoidLiquidationStreak`, `riskRewardRatioMet`, `quizAverageScore`, `allLessonsInTrack`,
`allBadgesInCategory`, `tasksCompleted`, `special`. `RootView` observes
`badgeStore.newUnlocks` and shows a `BadgeUnlockToast` that auto-dismisses after 3 seconds.

### 术语词典 / Glossary (`DictionaryStore.swift` + `DictionaryContent.swift`, 70 terms)

`DictionaryTerm` has `category` (通用 / 订单 / 保证金 / 杠杆 / 强平 / 风控 / 资金费率 / 心理 / 策略),
search, favorites, read-tracking. `TermDetailView` calls
`taskStore.recordProgress(metric: "readTermIDs", ...)` on appear.

### 学习分析 / Analytics (`AnalyticsStore.swift` + `AnalyticsView.swift`)

Shared `AnalyticsStore` aggregates `LearningAnalytics` — study minutes, quiz results,
`VirtualTradeStats` (long/short win rate, avg R-R, avg/max leverage, liquidation count,
max drawdown, funding paid/received), `RiskProfile` (conservative score), topic accuracy
for weak/strong topics. `AnalyticsView` is the 5th Portfolio tab.

### 交易日志 / Trade journal (`TradeJournalStore.swift` + `TradeJournalView.swift`)

4th Portfolio tab. `TradeJournalEntry` captures coin / side / emotion / decision / outcome
/ lesson / `relatedTradeID`. Composer autofills from
`engine.tradeHistory.first`; saving calls
`taskStore.recordProgress(metric: "tradeJournalEntry", value: Double(count))`.

### 首次启动 onboarding (`LearnOnboardingView.swift`)

First-launch flow explains virtual trading, the 5 tracks, and how progress is saved.

---

## 虚拟交易引擎 / VirtualTradingEngine

`Core/VirtualTrading/VirtualTradingEngine.swift` is the `@MainActor ObservableObject` that
simulates Hyperliquid perp trading against live market prices — no signing, no `/exchange`,
no real fund movement. It is the engine the Learn system binds to.

**Models (`VirtualTradingModels.swift`):** `MarginMode` (`.cross` / `.isolated`),
`VirtualPortfolio` (cash balance + equity), `VirtualPosition` (entry / mark / uPnL /
liquidation / margin mode / leverage), `VirtualOpenOrder`, `VirtualTrade` (history),
`FundingRateSnapshot`.

**Order API:**

```swift
func placeMarketOrder(coin:assetID:isBuy:size:currentPrice:
                      leverage:marginMode:reduceOnly:) -> Bool
func placeLimitOrder(coin:assetID:isBuy:limitPrice:size:
                     leverage:marginMode:reduceOnly:) -> Bool
func checkLimitOrders(currentPrices: [String: Double])
func setStopLoss(coin:price:) -> Bool
func setTakeProfit(coin:price:) -> Bool
func checkStopLossTakeProfit(currentPrices: [String: Double])
func checkLiquidations(currentPrices: [String: Double])
func applyFundingRates(rates: [String: Double])
func applyFundingIfDue(rates: [String: Double])
```

- **Market/limit orders** validate `currentPrice > 0`, `size > 0`, `leverage >= 1`; compute
  notional, margin needed (`notional / leverage`), update portfolio cash/positions.
- **Limit orders** rest in `openOrders` and fill in `checkLimitOrders` when price crosses.
- **SL/TP** are real trigger hooks on positions — `TradeViewModel.submit` routes the SL/SL
  ticket kinds to `setStopLoss` / `setTakeProfit` directly (not via limit-order masquerade).
- **Liquidation** (`checkLiquidations`) marks positions liquidated when maintenance margin
  is breached; `lastLiquidation` surfaces the event for the `avoidLiquidationStreak` task.
- **Funding** (`applyFundingRates` / `applyFundingIfDue`) accrues periodic funding cost or
  income based on signed position notional and the live perp funding rate from
  `PerpMarket.funding`. `RootView`'s Portfolio refresh loop calls `applyFundingIfDue`.

**Trade ticket integration (`TradeView` + `TradeViewModel`):** the ticket exposes a leverage
`Slider` (1...`maxLeverageForSelectedMarket`, integer step, preset chips 1/5/10/20/50) and
a Cross / Isolated margin toggle. `submitVirtual` passes both into
`placeMarketOrder` / `placeLimitOrder`; the submit message reads
`"Virtual \(side) \(leverage)x \(marginMode) @ \(price)"`. Related metrics tracked on submit:
`leverageMin`, `usedMarginModeCross`, `usedMarginModeIsolated`, `bothMarginModesUsed`,
`stopLossSetCount`, `takeProfitSetCount`, `riskRewardRatioMin`.

**K-line in Trade tab:** `tradeChartSection` renders the same
`LightweightCandleChartView` (TradingView Lightweight Charts in `WKWebView`) as CoinDetail,
with interval chips `1m / 5m / 15m / 1h / 1d` and a live/connecting/offline status dot.

---

## 项目目标 / Project goals

### Vision

做一个**快、稳、安全、原生**的 Hyperliquid iOS 客户端 —— 让用户在手机上获得不弱于 Web 端的
交易体验：实时行情、流畅下单、清晰的仓位与盈亏，且全程自托管(私钥不离开设备)。

### 核心目标 (what success looks like)

1. **完整交易闭环** — 永续合约下单 / 撤单 / 改单 / 平仓，市价 + 限价 + 止盈止损(TP/SL)。
2. **实时数据** — 价格、订单簿、成交、用户事件经 WebSocket 推送，行情更新延迟 < 1s。
3. **自托管安全** — agent 钱包模式 + Keychain/Secure Enclave，签名前生物识别确认；
   App 永远拿不到、也不需要主钱包私钥。
4. **账户视图** — 实时权益、保证金、未实现盈亏、历史成交。
5. **原生品质** — 遵循 Apple HIG，深色优先，Dynamic Type / VoiceOver 可用，达到上架标准。

### 量化验收标准 (definition of done, v1.0)

- [ ] 能在主网真实下单并成交，订单状态实时回显。
- [ ] 行情页跟随官方 perp + spot universe 自动刷新，币种详情含 K 线 + 订单簿 + 成交。
- [ ] Portfolio 实时显示仓位与 PnL，数值与官方 Web 端一致。
- [ ] 冷启动到首屏可交互 < 2s；WebSocket 断线自动重连。
- [ ] 关键签名动作 100% 经生物识别确认；私钥仅存于 Keychain(device-only)。
- [ ] 无障碍审查通过；App Store 审核所需素材齐备。

### 非目标 / Non-goals (至少 v1 不做)

- ❌ Android / Web(本仓库只做 iOS 原生)。
- ❌ 法币出入金 / on-ramp。
- ❌ 做成一个通用钱包(只对接 Hyperliquid 交易所需的签名)。
- ❌ 社交 / 跟单 / 行情社区功能。
- ❌ 自建后端(直连 Hyperliquid 公开 API,无中间服务器)。

---

## Tech stack

- **Language / UI:** Swift 5 (Xcode 26 toolchain, default actor isolation = MainActor), SwiftUI
- **Min target:** iOS 26.5
- **Concurrency:** `async/await`, actors for network services
- **Persistence:** Keychain (secrets), `@AppStorage` (prefs), `UserDefaults` (learn progress /
  badges / glossary / journal / tasks / analytics)
- **Charting:** TradingView open-source Lightweight Charts wrapped via `WKWebView`
  (`LightweightCandleChartView`) — used by CoinDetail and the Trade tab K-line panel.
- **Design system:** `HLComponents` (panels, buttons, inputs, metrics) layered on
  `HLColor` / `HLTypography` / `HLSpacing` — mint `#97FCE4` accent on dark surfaces,
  monospaced digits for all numbers.
- **Dependencies:** local SwiftPM package `ThirdParty/HLsecp256k1`, wrapping Bitcoin Core
  `libsecp256k1` recovery signing only; remote SwiftPM package
  `reown-com/reown-swift` product `WalletConnect` for the upcoming WalletConnect transport
  (see [Dependency decisions](#dependency-decisions)).
- **Project format:** Xcode 16 file-system-synchronized groups
  (`PBXFileSystemSynchronizedRootGroup`) — **new `.swift` files under `Hyperliquid/` auto-join
  the build; no `project.pbxproj` editing required.**

---

## Project structure

```
Hyperliquid/
├── HyperliquidApp.swift          App entry — injects WalletManager + Learn/Task/Badge/
│                                  Dictionary/Analytics/Journal stores, forces dark mode
├── App/
│   └── RootView.swift            4-tab shell (Markets · Trade · Account · Learn) +
│                                  badge-unlock toast overlay + engine↔taskStore binding
├── DesignSystem/
│   ├── HLColor.swift             Brand mint + dark surfaces + up/down semantics
│   ├── HLTypography.swift       Type tokens (monospaced digits for numbers)
│   ├── HLSpacing.swift           8pt grid + radii
│   ├── HLStateView.swift         Reusable loading / empty / error states
│   └── HLComponents.swift        Panels / buttons / inputs / metrics (HLMetricRow, …)
├── Core/
│   ├── Networking/
│   │   ├── HyperliquidEnvironment.swift   mainnet/testnet endpoints (info/exchange/ws/evm)
│   │   ├── InfoService.swift              read-only public reads: perp + spot meta, books, candles
│   │   ├── ExchangeService.swift          signed write actions — orders/cancels (actor)
│   │   ├── HyperliquidWebSocket.swift     live subscription transport
│   │   └── HyperliquidError.swift         typed errors
│   ├── Models/
│   │   ├── Market.swift                   market identity/display, OrderBook, Candle, trades
│   │   └── Account.swift                  AccountState, positions, open orders, fills
│   ├── Security/
│   │   ├── KeychainStore.swift            Keychain wrapper (device-only, no iCloud sync)
│   │   ├── ActionSigning.swift            signing abstraction + EIP712Signature
│   │   ├── HyperliquidL1Signing.swift     ordered msgpack + keccak + EIP-712 Agent digest
│   │   ├── Secp256k1Signer.swift          app adapter for local recoverable ECDSA signing
│   │   └── WalletManager.swift            agent-wallet state machine + ActionSigning
│   └── VirtualTrading/                    LEARN simulation engine (no signing, no /exchange)
│       ├── VirtualTradingModels.swift     MarginMode, VirtualPortfolio, Position, Trade, Funding
│       └── VirtualTradingEngine.swift     market/limit orders, SL/TP, liquidation, funding accrual
└── Features/
    ├── Markets/      MarketsView + MarketsViewModel + LightweightCandleChartView
    │                 (LIVE · root tab · favorites filter)
    ├── Trade/        TradeView + TradeViewModel
    │                 (safe ticket + embedded K-line + leverage/margin slider · root tab)
    ├── Portfolio/    PortfolioView + ViewModel + TradeJournalStore + TradeJournalView
    │                 (read-only account + journal/analytics tabs · root tab)
    ├── Learn/        LearnView · LearnCurriculum (28 lessons) · LearnLessonDetailView
    │                 · LearnProgressStore · LearnOnboardingView · GuidedTaskStore +
    │                 GuidedTaskContent (31 tasks) · BadgeStore + BadgeContent (37 badges)
    │                 · BadgesView · DictionaryStore + DictionaryContent (70 terms) +
    │                 DictionaryView · AnalyticsStore + AnalyticsView · InteractiveDemos
    │                 (LeverageSliderDemo · RiskRewardDemo) · TasksView (root tab)
    ├── Vaults/       VaultsView                       (not routed until real vault APIs are modeled)
    └── Settings/     SettingsView                     (env switch · wallet status · top-chrome gear sheet)
```

---

## Hyperliquid API architecture

Hyperliquid exposes two layers; this app uses both.

- **HyperCore** — the high-performance L1 order book (perps + spot). Accessed via HTTP/WS:
  - `POST /info` — public reads (market meta, prices, account state). **No auth.**
  - `POST /exchange` — write actions (orders, cancels, transfers). **EIP-712 signed.**
  - `wss://…/ws` — live subscriptions (`allMids`, `l2Book`, `trades`, `clearinghouseState`,
    `openOrders`, `userFills`, `userEvents`).
- **HyperEVM** — EVM-compatible chain (JSON-RPC at `…/evm`) for HYPE gas, smart contracts,
  token swaps, and the broader builder-tools ecosystem (oracles, indexers, bridges, AA wallets).
  Reserved for later phases (on-chain swaps / deposits).

**Signing model (`/exchange`):** every action is `{ action, nonce, signature, vaultAddress? }`
where `nonce` is a millisecond timestamp and `signature` is EIP-712 over the action hash
(msgpack + keccak256). Asset encoding: perps use the universe index; spot uses `10000 + index`.

Reference docs:

- API: [https://hyperliquid.gitbook.io/hyperliquid-docs/for-developers/api](https://hyperliquid.gitbook.io/hyperliquid-docs/for-developers/api)
- Builder / HyperEVM tools: [https://hyperliquid.gitbook.io/hyperliquid-docs/builder-tools](https://hyperliquid.gitbook.io/hyperliquid-docs/builder-tools)
- Support: [https://hyperliquid.gitbook.io/hyperliquid-docs/support](https://hyperliquid.gitbook.io/hyperliquid-docs/support)

---

## Security model — agent (API) wallet pattern

This is the **single most important architectural decision** for a self-custody trading app.
We follow Hyperliquid's recommended agent-wallet pattern rather than holding the main key:

1. The user's **main wallet** (funded account) signs a one-time `approveAgent` action.
2. The app generates an **agent wallet** key locally and stores **only that key** in the
   Keychain (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`, no iCloud sync).
3. Day-to-day orders/cancels are signed by the **agent**, which **can trade but cannot
   withdraw**. A compromised device cannot drain the account, and the agent is revocable
   from the main wallet.

Hardening on the roadmap: Secure Enclave-backed, non-extractable key; biometric gate on signing.

---

## 开发计划 / Development plan

分 6 个阶段(Phase 0–5),每阶段都是一个可交付、可验收的闭环。原则:**先把只读链路做扎实
再碰签名;每加一个写动作都先在 testnet 验证;每个阶段结束更新本 README。**

| Phase | 主题                     | 状态                              | 解锁的能力               |
| ----- | ------------------------ | --------------------------------- | ------------------------ |
| 0     | Foundation               | ✅ done                           | 可编译、行情已接通的地基 |
| 1     | 实时行情                 | 🚧 implemented, QA next           | 看盘:实时价格/订单簿/K线 |
| 2     | 账户(只读)               | 🚧 foundation implemented         | 连接地址,看仓位与盈亏    |
| 3     | **交易(签名写入)** | 🚧 signing foundation implemented | 核心产品:真实下单        |
| 4     | 深度功能                 | ⏳                                | 现货/划转/TWAP/Vault     |
| 5     | 打磨上架                 | ⏳                                | App Store 可发布         |

---

### ✅ Phase 0 — Foundation (已完成)

**目标:** 一个能编译、行情真实接通、架构清晰的地基。
**交付物:** 设计系统、环境配置、`InfoService`(只读已上线)、`ExchangeService`/WebSocket 骨架、
安全脚手架(agent 钱包 + Keychain)、5-Tab 外壳、深色主题。
**验收:** ✅ `iphonesimulator26.5` 零错误零警告;✅ Markets 显示主网真实 230+ 永续。

---

### 🚧 Phase 1 — 实时行情 (implemented, QA next)

**目标:** 把 Markets 从"一次性快照"升级为实时看盘,并提供币种详情页。
**关键任务**

- [X] `HyperliquidWebSocket` 增加重连 + 指数退避 + 心跳;暴露按 channel 分发的解析。
- [X] 订阅 `allMids` → Markets 列表价格实时跳动(含涨跌色闪动)。
- [X] **币种详情页**:`l2Book`(订单簿) + `trades`(最近成交) 实时滚动。
- [X] K 线图:用 `candleSnapshot`(REST 拉历史) + WebSocket 增量,Swift Charts 渲染,
  支持 1m/5m/15m/1h/1d 周期切换。
- [X] 资金费率 / 持仓量 / 24h 量在详情页头部展示。
  **交付物:** 实时 Markets + `CoinDetailView`(图表/订单簿/成交三段)。
  **验收:** ✅ 实机模拟器启动与主网 live 数据渲染通过;✅ build 零错误零警告;
  ⏳ 还需专项验证:价格更新延迟 < 1s、切后台再回前台自动重连、弱网降级与错误态。
  **风险:** WebSocket 高频更新导致列表抖动/掉帧 → 用节流(throttle)+ 差分刷新(diffable)。

---

### 🚧 Phase 2 — 账户(只读) (foundation implemented)

**目标:** 在不下单的前提下,接入真实账户数据。
**关键任务**

- [X] 地址接入:支持手动粘贴地址(只读);WalletConnect 捕获主钱包地址待接入。
- [X] `clearinghouseState` → 解析为强类型 `AccountState`(权益/保证金/可用)。
- [X] Portfolio:仓位列表(方向/规模/开仓价/标记价/未实现盈亏/清算价)。
- [X] 未成交订单列表 + 历史成交(`openOrders` / `userFills`)。
- [X] WebSocket `clearinghouseState` / `openOrders` / `userFills` 基础订阅驱动账户页刷新。
  **交付物:** 可用的 Portfolio 页(只读),Settings 显示已连接地址。
  **验收:** ✅ Settings 手动保存只读地址;✅ Portfolio 读取主网真实账户汇总/仓位;
  ✅ open orders 空态与 recent fills 列表渲染通过;
  ✅ Portfolio 用户 WebSocket snapshot 进入 Live 状态并刷新 fills;
  ✅ Settings mainnet/testnet 切换会重建 Markets/Portfolio 服务并显示当前网络;
  ⏳ 还需专项验证:与官方 Web 端逐项对账、有活跃仓位/订单账户的事件级 WS 更新。
  **风险:** 账户响应字段多且嵌套 → 单独建 `Account` 模型层并写单测覆盖解析。

---

### ⏳ Phase 3 — 交易(签名写入) ← **解锁核心产品**

**目标:** 打通真实下单闭环。这是整个项目价值所在。
**前置依赖:** secp256k1 + keccak256 签名后端已敲定并接入;已支持手动导入已授权
agent key;已支持 Testnet `approveAgent` 外部签名提交;下一步是 WalletConnect 主钱包签名和
testnet 全链路验证。
**关键任务**

- [X] 正确建模 perp asset id:`PerpMarket.assetID = meta.universe index`;`/exchange`
  下单 action 单笔订单编码 `a` 为 asset id,不再只依赖 coin 字符串。
- [X] 安全下单工单(Order Ticket)基础版:市场选择、买/卖、限价/市价(IOC + slippage)、
  size、reduce-only、TIF、notional 估算、asset id 展示。
- [X] 写入安全门禁:只有 `Testnet + agentReady + ticket valid` 才允许提交;当前 read-only/
  locked 状态下按钮保持 disabled;所有提交仍先经过 signer,不会发 unsigned `/exchange` 请求。
- [X] 实现有序 action wire 模型 + MsgPack encoder + Keccak-256 action hash,并对齐官方
  Python SDK ETH IOC 订单测试向量(`0fcbeda5…eac2908`)。
- [X] 将 `ExchangeService` 改为同时构造 JSON action 和有序签名 payload,避免 Swift
  Dictionary 顺序影响签名字节。
- [X] 实现 Hyperliquid L1 `Agent` EIP-712 typed-data digest(`Exchange`, chainId `1337`,
  zero verifying contract),并用官方 dummy action 签名向量复现 mainnet/testnet r/s/v。
- [X] 接入 secp256k1 签名后端,对 32-byte EIP-712 digest 产出 `{r,s,v}`;
  已用官方 dummy digest/key 验证签名可恢复目标 Ethereum 地址。**尚未跑 testnet 实单**。
- [X] Settings 支持手动导入已授权 agent 私钥:校验 32-byte hex、用 secp256k1 预签名拒绝
  无效 key、存入 device-only Keychain,并在重启时恢复 `agentReady`。
- [X] `approveAgent` Testnet 外部签名提交流:生成 pending agent → 复制 EIP-712 typed data →
  粘贴主钱包签名 → POST `/exchange` 成功后激活 Keychain。**WalletConnect 直连签名未做**。
- [X] `approveAgent` 签名数据本地过期处理:复制出的 EIP-712 typed data 10 分钟后失效,
  Settings 会拒绝提交旧 nonce 签名并要求重新复制/签名。
- [X] **生物识别门禁**:每次签名动作前 Face ID/Touch ID 确认。
- [X] TP/SL 触发单基础版:Trade 票据支持止盈/止损,编码官方 `t.trigger`
  (`triggerPx`/`isMarket`/`tpsl`)并用 `positionTpsl` 分组;当前实现为
  `reduceOnly + market trigger`,仍需 testnet 实盘 QA。
- [X] 杠杆更新:Trade 票据支持 Cross/Isolated + leverage 输入,按官方
  `updateLeverage` action(`asset`/`isCross`/`leverage`)签名提交;仍需 live QA。
- [X] 下单工单(Order Ticket)增强:逐仓保证金金额调整 UI,只在 Isolated 模式显示,走真实
  `updateIsolatedMargin` action,并受 `Testnet + agentReady` 门禁约束。
- [X] 下单工单(Order Ticket)增强:按官方 tick/lot size 规则校验 `szDecimals` 数量精度,
  以及 perp limit/trigger price 的小数位(`6 - szDecimals`)和 5 位有效数字规则。
- [X] 下单工单(Order Ticket)增强:市价 IOC 与 TP/SL 触发市价单的 App 生成执行价会按同一规则
  tick-round;买单向上、卖单向下,确保预估价和实际提交价一致且不生成非法价格。
- [X] 下单工单(Order Ticket)增强:非 reduce-only、非 TP/SL 的开仓/增仓订单要求至少
  `10 USDC` 名义价值;小额 reduce-only 仍允许走平仓路径。
- [X] 下单工单(Order Ticket)增强:接入当前主账户 `clearinghouseState`,在 Trade 票据显示真实
  `withdrawable` 可用余额和当前交易对仓位;reduce-only 与 TP/SL 触发单会按真实仓位方向和
  数量拦截无仓位、反向减仓、超额减仓。
- [X] 下单工单(Order Ticket)增强:市价 IOC 订单基于实时 `l2Book` 估算簿内均价、滑点和深度覆盖率;
  TP/SL 明确提示触发后按当时订单簿成交,不做不可验证的预测。
- [X] 下单工单(Order Ticket)增强:保证金/强平价估算。Trade 票据读取官方
  `meta.marginTables` / `marginTableId`,按 tier 计算开仓初始保证金、维持保证金,
  并基于 `clearinghouseState` 的账户权益或逐仓 `marginUsed` 给出强平估算;全仓估算
  明确标注为账户级近似,仍需 live QA 和官方 Web 对账。
- [X] 撤单 / 改单 / 一键平仓:Portfolio 只在 `Testnet + agentReady` 显示写入按钮;撤单走
  `cancel`,改单走官方 SDK 同路径 `batchModify`,平仓走 `reduceOnly + IOC` 反向订单。
- [X] 错误处理:签名失败、nonce 过期、被拒单、余额不足等都有明确 UI 反馈;交易所原始返回
  仍保留在提示里,方便 Testnet QA 和官方 Web 对账。
  **交付物:** 当前:安全可填写的 Trade 页、正确 exchange action 建模、官方向量对齐的 action
  hash + EIP-712 Agent digest、本地 secp256k1 `{r,s,v}` 签名、Settings 手动 agent key 导入;
  最终:可在 testnet →
  mainnet 真实下单的 Trade 页。
  **验收:** 当前:✅ mainnet/testnet Trade 票据加载真实市场;✅ asset id 随网络切换正确变化;
  ✅ read-only/locked 状态下提交按钮禁用;✅ action hash 与官方 Python SDK 测试向量一致;
  ✅ EIP-712 Agent digest 可复现官方 dummy action mainnet/testnet 签名向量;
  ✅ 本地 secp256k1 recoverable signature 经 Python `eth_keys` 恢复到预期地址;✅ Settings 可导入
  已授权 agent key 到 Keychain 并恢复 `agentReady`;✅ Settings 可提交真实 Testnet
  `approveAgent` user-signed action,且不再提供本地假激活;✅ XcodeBuildMCP build-run 零错误零警告。
  最终:testnet 全动作通过 → mainnet 小额验证;签名 100% 经生物识别;
  无任何未签名请求发出。
  **风险(最高):** 签名实现错误会导致下单失败甚至资产风险。缓解:对照官方 SDK 的签名向量做
  逐字节比对单测;mainnet 前强制 testnet 全覆盖;金额二次确认。

---

### ⏳ Phase 4 — 深度功能

**目标:** 补齐让 App "好用"的进阶能力。
**关键任务**

- [ ] 现货(spot)市场与交易(资产编码 `10000 + index`)。
- [ ] 划转:spot ↔ perp、子账户、提现到 EVM 链。
- [X] dead-man's-switch(schedule cancel):Settings 交易保护支持 60 秒后全撤与取消保护,走官方
  `scheduleCancel` signed action。**仍需 testnet 实盘 QA。**
- [ ] TWAP / 计划单。
- [ ] Vault 浏览与申赎。
- [ ] HyperEVM:经 builder-tools(聚合器/桥)做链上 swap 与充值。
  **交付物:** 现货 + 划转 + Vault + 部分 HyperEVM 能力。
  **验收:** 各资金动作 testnet 通过;HyperEVM 调用走独立 RPC 路径且与 L1 签名隔离。

---

### ⏳ Phase 5 — 打磨与上架

**目标:** 达到 App Store 发布质量。
**关键任务**

- [ ] 推送通知:成交、临近清算预警。
- [ ] Spotlight 索引、主屏 Widget(行情/仓位)。
- [ ] 无障碍审查:VoiceOver、Dynamic Type、对比度、Reduce Motion。
- [ ] 性能:冷启动 < 2s、列表 60fps、内存与电量审查。
- [ ] App Store 素材(图标/截图,品牌资源已在 Assets 目录就绪)、隐私清单、合规文案。
  **交付物:** 可提交审核的 v1.0。
  **验收:** [项目目标的量化验收标准](#量化验收标准-definition-of-done-v10) 全部勾选。

---

## 下一步开发方向 / Next priorities (sequenced)

基于上面的[完成情况盘点](#完成情况盘点--completion-status-2026-06-17-code-verified),
按"先把交易闭环做真、做安全,再扩功能"的顺序排定。每一项都以 **testnet 实测**为验收,
完成后更新 Changelog。

### M1 — 闭合交易闭环(testnet)← 当前最高优先级

目标:在 testnet 上真正下单成功并看到正确状态,这是把"签名底座"变成"可用产品"的关键一跳。

- [X] **下单回执解析**:把 `/exchange` 响应建模为 `resting(oid) / filled(avgPx, sz) / error(msg)`,
  Trade 页给出明确成功/失败反馈,替换当前的原始字典字符串。
- [X] **签名前生物识别**:`LocalAuthentication` 门禁,每次签名动作前 Face ID/Touch ID 确认。
- [X] **撤单 UI**:Portfolio 未成交订单行在 `Testnet + agentReady` 时显示真实"撤单"按钮,
  通过 `ExchangeService.cancelOrders` 签名提交;主网/只读状态不显示写入按钮。
- [X] **平仓 UI**:Portfolio 仓位行在 `Testnet + agentReady` 时显示真实"平仓"按钮,
  二次确认后发送 `reduceOnly + IOC` 反向订单;主网/只读状态不显示写入按钮。
- [X] **nonce 管理**:`ExchangeService` actor 内单调递增 nonce,避免毫秒时间戳碰撞导致被拒。
- [X] **agent action 过期保护**:`ExchangeService` 按官方 SDK 的 `expiresAfter` 语义为
  agent-signed L1 writes 加 30 秒过期时间戳,并把同一个值纳入签名字节和 `/exchange`
  请求体;`approveAgent` 这类 user-signed action 仍不带 `expiresAfter`。
- [X] **WS 重连后 REST 快照补齐**:断线重连后用 REST 拉一次快照纠正可能丢失的增量。
- [ ] **testnet 全链路 QA**:导入已授权 agent → 下限价/市价单 → 撤单 → 平仓,逐项对账。

### M2 — Agent 授权体验闭环

目标:让用户无需离开 App 就能从"只读"走到"可交易"。

- [X] App 内生成 pending agent 私钥并暂存 Keychain;只有真实授权成功后才激活。
- [X] Testnet `approveAgent` 外部签名提交:复制官方结构 EIP-712 typed data,粘贴 `{r,s,v}`,
  POST `/exchange`;移除"已授权"假按钮。
- [X] WalletConnect 底座:建模 `eth_signTypedData_v4` approveAgent 请求、Project ID 配置状态、
  SDK linked 状态,Settings 显示真实 readiness 并可复制 WC 请求用于集成验证。
- [X] WalletConnect transport 代码路径:Reown SDK 已链接并可由 `HL_WALLETCONNECT_PROJECT_ID`
  注入 Project ID;Settings 已接真实 pairing URI、session 状态、断开 session、
  `eth_signTypedData_v4` 请求、钱包返回签名解析、以及签名后提交 `approveAgent` 激活
  pending agent。无 session / 地址链方法不匹配时不会显示成可用。
- [ ] WalletConnect live QA:配置真实 Reown Project ID,用兼容主钱包跑通 pairing → EIP-712
  签名 → Testnet `approveAgent` accepted → pending agent 激活。
- [X] `approveAgent` 签名数据过期处理:typed data 10 分钟后拒绝提交,强制生成新 nonce。
- [X] `approveAgent` Agent 到期处理:Settings 生成的 typed data 默认把 `agentName` 写成
  `name valid_until <ms>`,支持 1-180 天有效期,避免授权一个长期无限期 agent。
- [ ] 撤销 agent。

### M3 — 工程化与质量基线(与 M1 并行)

- [X] **消除 1 条编译告警**(`InfoService.swift:103`),恢复 0 警告基线。
- [X] **新增 App 测试 target**:覆盖 msgpack/action 编码(对官方向量)、账户与行情 JSON 解析、
  `OrderRequest` 编码、exchange 回执解析、nonce 单调递增、`approveAgent` action 与签名解析。
- [X] **安全门禁回归测试**:覆盖 signer 失败时 `ExchangeService` 不会 POST 未签名 action,
  以及 Trade 下单/杠杆更新在 Mainnet 下会先于票据校验被拒绝。
- [X] 把 App tests + secp256k1 包测试纳入 CI:新增 GitHub Actions workflow,动态选择可用
  iPhone Simulator,跑 `xcodebuild test` + `swift test --package-path ThirdParty/HLsecp256k1`;
  本地已验证 workflow YAML 与等价命令,远端 CI 首跑仍需在推送后确认。
- [X] **重连快照恢复测试**:新增 service protocol 注入点和 mock WebSocket,覆盖 Markets、
  CoinDetail、Trade、Portfolio 收到 `connection/reconnected` 后重新拉 REST 快照并恢复
  `Live` 状态。
- [X] **仓库卫生**:已补 `.gitignore`;源码已提交(221 files, 52.5k lines);`ThirdParty/HLsecp256k1/.build`(203M)未入库。

### M4 — 订单能力增强

- [X] TP/SL 触发单基础版:按官方 Exchange endpoint 的 trigger order 结构编码
  `triggerPx`、`isMarket`、`tpsl`,并以 `positionTpsl` 提交;UI 强制 reduce-only,
  执行价由触发价与滑点计算。**仍需 testnet 实盘 QA。**
- [X] `updateLeverage` action + Trade UI:按官方字段 `asset`、`isCross`、`leverage` 编码并签名提交;
  **仍需 testnet 实盘 QA。**
- [X] `updateIsolatedMargin` 服务层 + Trade UI:按官方字段 `asset`、`isBuy`、`ntli` 编码并签名提交,
  USDC 金额转换为 signed 6-decimal micros;Trade 票据在 Isolated 模式显示 Add/Remove
  逐仓保证金入口,并只允许 `Testnet + agentReady` 提交。**testnet 实盘 QA 仍未完成。**
- [X] scheduleCancel 计划全撤保护:按官方字段 `type=scheduleCancel` + 可选 `time` 编码并签名提交;
  Settings 提供 Testnet-gated 的"60秒后全撤"和"取消保护"。**仍需 testnet 实盘 QA。**
- [X] 真实账户上下文:Trade 票据读取 `clearinghouseState.withdrawable` 与当前交易对仓位,
  并对 reduce-only / TP-SL 做仓位方向和数量校验。
- [X] 市价 IOC 滑点风险提示:Trade 票据按实时 `l2Book` 估算簿内均价、滑点和深度覆盖率。
- [X] 预估保证金/强平价:按官方 margin tiers 接入 Trade 风险估算行,并用单测覆盖 tier
  deduction、逐仓/全仓强平公式。**仍需 testnet/live 账户对账。**

### M5 — 有意识地放开主网

- [ ] 在 M1–M4 + testnet QA 全绿后,移除 `guard == .testnet` 硬关闭,改为主网下单二次确认 +
  首单小额提示;明确风险免责。

### M6+ — Phase 4/5

- [ ] 现货下单、划转/提现、TWAP、Vault、HyperEVM swap/充值。
- [ ] 通知(成交/临近清算)、Widget、Spotlight、无障碍审查、性能基线、App Store 上架素材。

---

## Dependency decisions

- **Crypto for signing (Phase 3, CHOSEN):** the app uses a local SwiftPM package,
  `ThirdParty/HLsecp256k1`, wrapping Bitcoin Core `libsecp256k1` with only the recovery signing
  module needed for Hyperliquid `{r,s,v}` output. This keeps the audit surface smaller than a full
  web3 SDK.
- **Rejected direct upstream SPM:** `21-DOT-DEV/swift-secp256k1` (`P256K`, `0.23.2`) was evaluated
  and verified capable of recoverable signing, but Xcode app builds failed during validation of its
  `SharedSourcesPlugin` build-tool plugin. The local wrapper vendors the needed C source directly
  and avoids that plugin path.
- **Verification:** `swift test --package-path ThirdParty/HLsecp256k1` checks the known
  Hyperliquid dummy digest/key and exact compact recoverable signature. A Python `eth_keys`
  cross-check recovered `0x14791697260E4c9A71f18484C9f997B308e59325` and verified the signature.
  App tests also verify `Secp256k1Signer.ethereumAddress` derives
  `0x14791697260e4c9a71f18484c9f997b308e59325` from the same known private key.
  The local signature is valid and recoverable; `r/s` may differ from Python `eth_account` outputs
  because deterministic nonce implementations can differ.
- **Write safety:** `WalletManager.sign` now computes the final Hyperliquid EIP-712 digest and signs
  it when an agent key exists in Keychain. Real order submission is still gated by
  `Testnet + agentReady + valid ticket`; normal locked/read-only states cannot send orders, and
  `ExchangeService` still never sends an unsigned `/exchange` action. Agent-signed L1 writes now
  include a 30-second `expiresAfter` timestamp in both the signature preimage and exchange envelope;
  user-signed `approveAgent` intentionally remains without `expiresAfter`.
- **WalletConnect:** the app links Reown `reown-swift` `WalletConnect` product at `2.3.0` through
  SwiftPM and pins resolved dependencies in Xcode's `Package.resolved`. The generated Info.plist
  includes `HLWalletConnectProjectID`, backed by the `HL_WALLETCONNECT_PROJECT_ID` build setting
  (empty by default). `WalletConnectSessionCoordinator` now configures Reown Sign, creates pairing
  URIs, tracks compatible sessions, sends `eth_signTypedData_v4`, waits for
  `sessionResponsePublisher`, parses the returned signature, and lets Settings submit
  `approveAgent`. Live wallet QA and Project ID configuration remain open.

---

## Build & run

```bash
# Build for simulator
xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid \
  -sdk iphonesimulator26.5 -destination 'platform=iOS Simulator,name=iPhone 17' build

# Or just open in Xcode and run (⌘R)
open Hyperliquid.xcodeproj
```

The Markets tab works immediately against mainnet — no account needed.

---

## Brand assets

`Hyperliquid/Assets.xcassets` ships official Hyperliquid artwork: app icons, HL logo variants
(mint/white/dark), HyperEVM/HyperCore/“Powered by Hyperliquid” marks, banner, and the full
`hypurr` mascot expression set. Brand accent is the signature **mint `#97FCE4`**
(set as `AccentColor`, dark variant).

---

## UI replication target

The visual target is Hyperliquid's mobile trading UI, grounded by the user's screenshots:

- `/Users/qingteng/Downloads/IMG_3060.jpg` — market detail chart tab with top wallet/header,
  symbol strip, chart/order-book/trades tabs, TradingView-style chart tools, bottom account tabs,
  and 3-tab bottom navigation.
- `/Users/qingteng/Downloads/IMG_3059.jpg` — full market selector with search, strict/all toggle,
  category tabs, favorites, leverage chips, volume/open-interest column, and price/24h change.
- `/Users/qingteng/Downloads/IMG_3062.jpg` — account overview with unified account metrics,
  deposit/withdraw/transfer actions, and compact bottom navigation.
- `/Users/qingteng/Downloads/IMG_3061.jpg` — trade ticket + live order book split screen with
  order type, margin mode, leverage, buy/sell segmented control, price/size inputs, slider,
  reduce-only / TP-SL toggles, estimates, and bottom account tabs.

Implementation stance: build a high-fidelity native SwiftUI version of these flows. Exact
TradingView parity for drawing tools and the full indicator ecosystem is a later specialist
workstream; the first pass should match the visible layout, data density, navigation, live order
book, candles, ticket controls, and account panels.

Progress:

- `IMG_3060` market detail chart page: 🚧 first native pass implemented. It now has compact
  Hyperliquid-style top chrome, a full `WLD-USDC`-style symbol strip, chart/order-book/recent-trades
  tabs, horizontal-only interval controls, TradingView-inspired candle + volume surface with left
  tool rail and right price axis, and the bottom account tabs visible in the first viewport. UX
  correction applied: no manual pull-to-refresh on this live market detail page; candles, order book,
  trades, and mid prices continue to update through the existing WebSocket feeds. Remaining polish:
  replace visual-only chart drawing/indicator controls with real chart-tool behavior and tune chart
  density across larger iPhones/iPads.
- `IMG_3062` account overview: 🚧 first native pass implemented. It now has the compact top chrome,
  unified account summary metrics, gauge-style account ratio, large account body, and
  deposit/contract↔spot/withdraw action dock. Remaining polish: wire real deposit/withdraw/transfer
  flows and tune connected-account states with active positions/orders.
- `IMG_3059` market selector/list: 🚧 first native pass implemented. It now has the dark dense
  search header, strict/all segmented search mode, horizontally scrolling category tabs, favorite
  stars, leverage chips, sortable volume/open-interest header, and live price/24h-change columns.
  UX correction applied: removed manual pull-to-refresh from the Markets screen because prices update
  automatically via WebSocket; category tabs are horizontal-only. Remaining polish: route the Trade
  market picker to this full selector and add true spot/HIP-3 data when those endpoints are modeled.
- `IMG_3061` trade + order-book screen: 🚧 first native pass implemented. It now has compact top
  chrome, symbol strip, left ticket controls, right live `l2Book` ladder, and account tabs. Remaining
  UX correction applied: removed the unused top-right switch, tightened typography/number precision,
  wired TP/SL trigger orders, wired Testnet-gated leverage updates, removed fake balance /
  margin-estimate rows, and replaced the balance/position portion with real `clearinghouseState`
  account context. It now also shows docs-backed opening-margin, maintenance-margin tier, and
  liquidation estimate rows using official `marginTables` plus account equity / isolated margin
  context. Remaining polish: sizing should be tuned for larger iPhone widths; margin and liquidation
  estimates still need live account comparison against Hyperliquid Web.
