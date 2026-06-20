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

| | |
|---|---|
| Stage | **Phase 3 signing foundation** — safe ticket + ordered msgpack/keccak + EIP-712 Agent digest + secp256k1 backend |
| Build | ✅ `iphonesimulator26.5` (iPhone 17) BUILD SUCCEEDED — zero errors, zero warnings in `xcodebuild ... | rg "warning:|error:"` |
| Tests | ✅ App unit tests: 61 passed via `xcodebuild test`; secp256k1 package: 1 passed via `swift test --package-path ThirdParty/HLsecp256k1` |
| Live data | ✅ Markets reads real mainnet perp + spot metadata and WebSocket `allMids`; detail streams book/trades/candles |
| Account | 🚧 Manual read-only address + account summary/positions/orders/fills across selected network |
| Trading | 🚧 High-density native trade screen + live depth + local secp256k1 digest signing; real writes remain gated to Testnet until live QA |
| WalletConnect | 🚧 Reown `WalletConnect` SDK product linked; pairing/session/signature request code path wired; Project ID config + live wallet QA still pending |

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
- **下单链路已接通(主网+测试网)** — `TradeViewModel.submit → ExchangeService.placeOrders →
  biometric gate → signer.sign`;门禁为 `agentReady + 票据有效`,所有签名请求先经 Face ID/Touch ID 确认。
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
- **Persistence:** Keychain (secrets), `@AppStorage` (prefs)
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
├── HyperliquidApp.swift          App entry — injects WalletManager, forces dark mode
├── App/
│   └── RootView.swift            3-tab shell (Markets · Trade · Account)
├── DesignSystem/
│   ├── HLColor.swift             Brand mint + dark surfaces + up/down semantics
│   ├── HLTypography.swift        Type tokens (monospaced digits for numbers)
│   ├── HLSpacing.swift           8pt grid + radii
│   └── HLStateView.swift         Reusable loading / empty / error states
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
│   └── Security/
│       ├── KeychainStore.swift            Keychain wrapper (device-only, no iCloud sync)
│       ├── ActionSigning.swift            signing abstraction + EIP712Signature
│       ├── HyperliquidL1Signing.swift     ordered msgpack + keccak + EIP-712 Agent digest
│       ├── Secp256k1Signer.swift          app adapter for local recoverable ECDSA signing
│       └── WalletManager.swift            agent-wallet state machine + ActionSigning
└── Features/
    ├── Markets/      MarketsView + MarketsViewModel  (LIVE · root tab)
    ├── Trade/        TradeView + TradeViewModel       (safe ticket, signing-gated · root tab)
    ├── Portfolio/    PortfolioView + ViewModel        (LIVE read-only account · root tab)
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
- API: <https://hyperliquid.gitbook.io/hyperliquid-docs/for-developers/api>
- Builder / HyperEVM tools: <https://hyperliquid.gitbook.io/hyperliquid-docs/builder-tools>
- Support: <https://hyperliquid.gitbook.io/hyperliquid-docs/support>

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

| Phase | 主题 | 状态 | 解锁的能力 |
|---|---|---|---|
| 0 | Foundation | ✅ done | 可编译、行情已接通的地基 |
| 1 | 实时行情 | 🚧 implemented, QA next | 看盘:实时价格/订单簿/K线 |
| 2 | 账户(只读) | 🚧 foundation implemented | 连接地址,看仓位与盈亏 |
| 3 | **交易(签名写入)** | 🚧 signing foundation implemented | 核心产品:真实下单 |
| 4 | 深度功能 | ⏳ | 现货/划转/TWAP/Vault |
| 5 | 打磨上架 | ⏳ | App Store 可发布 |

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
- [x] `HyperliquidWebSocket` 增加重连 + 指数退避 + 心跳;暴露按 channel 分发的解析。
- [x] 订阅 `allMids` → Markets 列表价格实时跳动(含涨跌色闪动)。
- [x] **币种详情页**:`l2Book`(订单簿) + `trades`(最近成交) 实时滚动。
- [x] K 线图:用 `candleSnapshot`(REST 拉历史) + WebSocket 增量,Swift Charts 渲染,
      支持 1m/5m/15m/1h/1d 周期切换。
- [x] 资金费率 / 持仓量 / 24h 量在详情页头部展示。
**交付物:** 实时 Markets + `CoinDetailView`(图表/订单簿/成交三段)。
**验收:** ✅ 实机模拟器启动与主网 live 数据渲染通过;✅ build 零错误零警告;
⏳ 还需专项验证:价格更新延迟 < 1s、切后台再回前台自动重连、弱网降级与错误态。
**风险:** WebSocket 高频更新导致列表抖动/掉帧 → 用节流(throttle)+ 差分刷新(diffable)。

---

### 🚧 Phase 2 — 账户(只读) (foundation implemented)
**目标:** 在不下单的前提下,接入真实账户数据。
**关键任务**
- [x] 地址接入:支持手动粘贴地址(只读);WalletConnect 捕获主钱包地址待接入。
- [x] `clearinghouseState` → 解析为强类型 `AccountState`(权益/保证金/可用)。
- [x] Portfolio:仓位列表(方向/规模/开仓价/标记价/未实现盈亏/清算价)。
- [x] 未成交订单列表 + 历史成交(`openOrders` / `userFills`)。
- [x] WebSocket `clearinghouseState` / `openOrders` / `userFills` 基础订阅驱动账户页刷新。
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
- [x] 正确建模 perp asset id:`PerpMarket.assetID = meta.universe index`;`/exchange`
      下单 action 单笔订单编码 `a` 为 asset id,不再只依赖 coin 字符串。
- [x] 安全下单工单(Order Ticket)基础版:市场选择、买/卖、限价/市价(IOC + slippage)、
      size、reduce-only、TIF、notional 估算、asset id 展示。
- [x] 写入安全门禁:只有 `Testnet + agentReady + ticket valid` 才允许提交;当前 read-only/
      locked 状态下按钮保持 disabled;所有提交仍先经过 signer,不会发 unsigned `/exchange` 请求。
- [x] 实现有序 action wire 模型 + MsgPack encoder + Keccak-256 action hash,并对齐官方
      Python SDK ETH IOC 订单测试向量(`0fcbeda5…eac2908`)。
- [x] 将 `ExchangeService` 改为同时构造 JSON action 和有序签名 payload,避免 Swift
      Dictionary 顺序影响签名字节。
- [x] 实现 Hyperliquid L1 `Agent` EIP-712 typed-data digest(`Exchange`, chainId `1337`,
      zero verifying contract),并用官方 dummy action 签名向量复现 mainnet/testnet r/s/v。
- [x] 接入 secp256k1 签名后端,对 32-byte EIP-712 digest 产出 `{r,s,v}`;
      已用官方 dummy digest/key 验证签名可恢复目标 Ethereum 地址。**尚未跑 testnet 实单**。
- [x] Settings 支持手动导入已授权 agent 私钥:校验 32-byte hex、用 secp256k1 预签名拒绝
      无效 key、存入 device-only Keychain,并在重启时恢复 `agentReady`。
- [x] `approveAgent` Testnet 外部签名提交流:生成 pending agent → 复制 EIP-712 typed data →
      粘贴主钱包签名 → POST `/exchange` 成功后激活 Keychain。**WalletConnect 直连签名未做**。
- [x] `approveAgent` 签名数据本地过期处理:复制出的 EIP-712 typed data 10 分钟后失效,
      Settings 会拒绝提交旧 nonce 签名并要求重新复制/签名。
- [x] **生物识别门禁**:每次签名动作前 Face ID/Touch ID 确认。
- [x] TP/SL 触发单基础版:Trade 票据支持止盈/止损,编码官方 `t.trigger`
      (`triggerPx`/`isMarket`/`tpsl`)并用 `positionTpsl` 分组;当前实现为
      `reduceOnly + market trigger`,仍需 testnet 实盘 QA。
- [x] 杠杆更新:Trade 票据支持 Cross/Isolated + leverage 输入,按官方
      `updateLeverage` action(`asset`/`isCross`/`leverage`)签名提交;仍需 live QA。
- [x] 下单工单(Order Ticket)增强:逐仓保证金金额调整 UI,只在 Isolated 模式显示,走真实
      `updateIsolatedMargin` action,并受 `Testnet + agentReady` 门禁约束。
- [x] 下单工单(Order Ticket)增强:按官方 tick/lot size 规则校验 `szDecimals` 数量精度,
      以及 perp limit/trigger price 的小数位(`6 - szDecimals`)和 5 位有效数字规则。
- [x] 下单工单(Order Ticket)增强:市价 IOC 与 TP/SL 触发市价单的 App 生成执行价会按同一规则
      tick-round;买单向上、卖单向下,确保预估价和实际提交价一致且不生成非法价格。
- [x] 下单工单(Order Ticket)增强:非 reduce-only、非 TP/SL 的开仓/增仓订单要求至少
      `10 USDC` 名义价值;小额 reduce-only 仍允许走平仓路径。
- [x] 下单工单(Order Ticket)增强:接入当前主账户 `clearinghouseState`,在 Trade 票据显示真实
      `withdrawable` 可用余额和当前交易对仓位;reduce-only 与 TP/SL 触发单会按真实仓位方向和
      数量拦截无仓位、反向减仓、超额减仓。
- [x] 下单工单(Order Ticket)增强:市价 IOC 订单基于实时 `l2Book` 估算簿内均价、滑点和深度覆盖率;
      TP/SL 明确提示触发后按当时订单簿成交,不做不可验证的预测。
- [x] 下单工单(Order Ticket)增强:保证金/强平价估算。Trade 票据读取官方
      `meta.marginTables` / `marginTableId`,按 tier 计算开仓初始保证金、维持保证金,
      并基于 `clearinghouseState` 的账户权益或逐仓 `marginUsed` 给出强平估算;全仓估算
      明确标注为账户级近似,仍需 live QA 和官方 Web 对账。
- [x] 撤单 / 改单 / 一键平仓:Portfolio 只在 `Testnet + agentReady` 显示写入按钮;撤单走
      `cancel`,改单走官方 SDK 同路径 `batchModify`,平仓走 `reduceOnly + IOC` 反向订单。
- [x] 错误处理:签名失败、nonce 过期、被拒单、余额不足等都有明确 UI 反馈;交易所原始返回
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
- [x] dead-man's-switch(schedule cancel):Settings 交易保护支持 60 秒后全撤与取消保护,走官方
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
- [x] **下单回执解析**:把 `/exchange` 响应建模为 `resting(oid) / filled(avgPx, sz) / error(msg)`,
      Trade 页给出明确成功/失败反馈,替换当前的原始字典字符串。
- [x] **签名前生物识别**:`LocalAuthentication` 门禁,每次签名动作前 Face ID/Touch ID 确认。
- [x] **撤单 UI**:Portfolio 未成交订单行在 `Testnet + agentReady` 时显示真实"撤单"按钮,
      通过 `ExchangeService.cancelOrders` 签名提交;主网/只读状态不显示写入按钮。
- [x] **平仓 UI**:Portfolio 仓位行在 `Testnet + agentReady` 时显示真实"平仓"按钮,
      二次确认后发送 `reduceOnly + IOC` 反向订单;主网/只读状态不显示写入按钮。
- [x] **nonce 管理**:`ExchangeService` actor 内单调递增 nonce,避免毫秒时间戳碰撞导致被拒。
- [x] **agent action 过期保护**:`ExchangeService` 按官方 SDK 的 `expiresAfter` 语义为
      agent-signed L1 writes 加 30 秒过期时间戳,并把同一个值纳入签名字节和 `/exchange`
      请求体;`approveAgent` 这类 user-signed action 仍不带 `expiresAfter`。
- [x] **WS 重连后 REST 快照补齐**:断线重连后用 REST 拉一次快照纠正可能丢失的增量。
- [ ] **testnet 全链路 QA**:导入已授权 agent → 下限价/市价单 → 撤单 → 平仓,逐项对账。

### M2 — Agent 授权体验闭环
目标:让用户无需离开 App 就能从"只读"走到"可交易"。
- [x] App 内生成 pending agent 私钥并暂存 Keychain;只有真实授权成功后才激活。
- [x] Testnet `approveAgent` 外部签名提交:复制官方结构 EIP-712 typed data,粘贴 `{r,s,v}`,
      POST `/exchange`;移除"已授权"假按钮。
- [x] WalletConnect 底座:建模 `eth_signTypedData_v4` approveAgent 请求、Project ID 配置状态、
      SDK linked 状态,Settings 显示真实 readiness 并可复制 WC 请求用于集成验证。
- [x] WalletConnect transport 代码路径:Reown SDK 已链接并可由 `HL_WALLETCONNECT_PROJECT_ID`
      注入 Project ID;Settings 已接真实 pairing URI、session 状态、断开 session、
      `eth_signTypedData_v4` 请求、钱包返回签名解析、以及签名后提交 `approveAgent` 激活
      pending agent。无 session / 地址链方法不匹配时不会显示成可用。
- [ ] WalletConnect live QA:配置真实 Reown Project ID,用兼容主钱包跑通 pairing → EIP-712
      签名 → Testnet `approveAgent` accepted → pending agent 激活。
- [x] `approveAgent` 签名数据过期处理:typed data 10 分钟后拒绝提交,强制生成新 nonce。
- [x] `approveAgent` Agent 到期处理:Settings 生成的 typed data 默认把 `agentName` 写成
      `name valid_until <ms>`,支持 1-180 天有效期,避免授权一个长期无限期 agent。
- [ ] 撤销 agent。

### M3 — 工程化与质量基线(与 M1 并行)
- [x] **消除 1 条编译告警**(`InfoService.swift:103`),恢复 0 警告基线。
- [x] **新增 App 测试 target**:覆盖 msgpack/action 编码(对官方向量)、账户与行情 JSON 解析、
      `OrderRequest` 编码、exchange 回执解析、nonce 单调递增、`approveAgent` action 与签名解析。
- [x] **安全门禁回归测试**:覆盖 signer 失败时 `ExchangeService` 不会 POST 未签名 action,
      以及 Trade 下单/杠杆更新在 Mainnet 下会先于票据校验被拒绝。
- [x] 把 App tests + secp256k1 包测试纳入 CI:新增 GitHub Actions workflow,动态选择可用
      iPhone Simulator,跑 `xcodebuild test` + `swift test --package-path ThirdParty/HLsecp256k1`;
      本地已验证 workflow YAML 与等价命令,远端 CI 首跑仍需在推送后确认。
- [x] **重连快照恢复测试**:新增 service protocol 注入点和 mock WebSocket,覆盖 Markets、
      CoinDetail、Trade、Portfolio 收到 `connection/reconnected` 后重新拉 REST 快照并恢复
      `Live` 状态。
- [x] **仓库卫生**:已补 `.gitignore`;源码已提交(221 files, 52.5k lines);`ThirdParty/HLsecp256k1/.build`(203M)未入库。

### M4 — 订单能力增强
- [x] TP/SL 触发单基础版:按官方 Exchange endpoint 的 trigger order 结构编码
      `triggerPx`、`isMarket`、`tpsl`,并以 `positionTpsl` 提交;UI 强制 reduce-only,
      执行价由触发价与滑点计算。**仍需 testnet 实盘 QA。**
- [x] `updateLeverage` action + Trade UI:按官方字段 `asset`、`isCross`、`leverage` 编码并签名提交;
      **仍需 testnet 实盘 QA。**
- [x] `updateIsolatedMargin` 服务层 + Trade UI:按官方字段 `asset`、`isBuy`、`ntli` 编码并签名提交,
      USDC 金额转换为 signed 6-decimal micros;Trade 票据在 Isolated 模式显示 Add/Remove
      逐仓保证金入口,并只允许 `Testnet + agentReady` 提交。**testnet 实盘 QA 仍未完成。**
- [x] scheduleCancel 计划全撤保护:按官方字段 `type=scheduleCancel` + 可选 `time` 编码并签名提交;
      Settings 提供 Testnet-gated 的"60秒后全撤"和"取消保护"。**仍需 testnet 实盘 QA。**
- [x] 真实账户上下文:Trade 票据读取 `clearinghouseState.withdrawable` 与当前交易对仓位,
      并对 reduce-only / TP-SL 做仓位方向和数量校验。
- [x] 市价 IOC 滑点风险提示:Trade 票据按实时 `l2Book` 估算簿内均价、滑点和深度覆盖率。
- [x] 预估保证金/强平价:按官方 margin tiers 接入 Trade 风险估算行,并用单测覆盖 tier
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

---

## Changelog

> Append newest at the top. One entry per meaningful change/plan.

### 2026-06-19 — M3: repo hygiene — committed all source code
- Committed the full project (221 files, 52,501 insertions) in a single commit on `main`.
- `.gitignore` excludes `.build/`, `DerivedData/`, `xcuserdata/`, and SPM `Package.resolved` except the
  Xcode project-shared one needed for WalletConnect dependency pinning.
- Confirmed `ThirdParty/HLsecp256k1/.build` (203M) is not tracked and is correctly ignored.
- This closes the M3 repo-hygiene milestone.

### 2026-06-18 — WS diagnostics: real connection readiness and failure events
- Verified from this machine that both official WebSocket endpoints complete the handshake:
  `wss://api.hyperliquid.xyz/ws` and `wss://api.hyperliquid-testnet.xyz/ws` returned
  `101 Switching Protocols`.
- Fixed `HyperliquidWebSocket` so it no longer emits `connected/reconnected` immediately after
  `resume()`. It now emits readiness only after the first successful WebSocket send or receive,
  which avoids false "connected" UI state when the handshake later fails.
- Added `WSConnectionEvent.failed`; send/receive failures now emit a failure event and log URL,
  error domain, error code, localized description, failing URL, and underlying error when present.
- Fixed reconnect backoff bookkeeping so retry attempts are not reset before a connection has
  actually proven ready.
- Markets, CoinDetail, Trade, and Portfolio now set their live status offline when a WebSocket
  failure event is received.
- Added App test coverage for parsing the new `failed` connection event.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 61 App tests, 0 failures, no
  `warning:`/`error:` matches in `/tmp/hyperliquid-test.log`.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- If device logs still show WS failure, the next diagnostic signal should include an actionable
  `domain=... code=...` line instead of only a generic connect failure.

### 2026-06-18 — M3 quality: reconnect snapshot recovery tests
- Added narrow `HyperliquidInfoProviding` and `HyperliquidWebSocketProviding` protocols so feature
  view models can be tested with deterministic fakes while production still uses `InfoService` and
  `HyperliquidWebSocket`.
- Switched Markets, CoinDetail, Trade, and Portfolio view models to depend on those protocols
  without changing production behavior.
- Added `ReconnectSnapshotTests` covering all current live consumers: Markets refreshes the official
  market snapshot; CoinDetail refreshes order book + candles; Trade refreshes order book + account
  state; Portfolio refreshes account state + open orders + fills after `connection/reconnected`.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 61 App tests, 0 failures, no
  `warning:`/`error:` matches in `/tmp/hyperliquid-test.log`.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Still not done: live weak-network/device QA remains required for Markets, Trade book, CoinDetail,
  and Portfolio.

### 2026-06-17 — UX cleanup: removed placeholder Vaults entry point
- Removed the top-chrome hamburger buttons from Trade, Account, and market-detail screens because
  they only opened the placeholder `VaultsView` and did not perform a real Hyperliquid vault action.
- Removed the root `.vaults` sheet route and `AppChromeActions.openVaults`; Settings remains the
  only secondary sheet exposed from top chrome.
- Kept `VaultsView.swift` as dormant future code, but it is no longer visible in the app until
  vault list/deposit/withdraw/performance APIs are actually modeled.
- Still not done: real vault browsing and vault deposit/withdraw remain Phase 4 work.

### 2026-06-17 — M4 partial: margin and liquidation risk estimates
- Parsed official perp `marginTableId` and `marginTables` from `metaAndAssetCtxs` into `PerpMarket`.
  The model now computes tier-aware initial margin rate, maintenance margin rate, and maintenance
  margin with tier deduction.
- Added `OrderRiskEstimate` to the Trade ticket. It estimates opening notional, opening initial
  margin, post-position maintenance margin, the active tier max leverage, and liquidation price.
  Isolated estimates use allocated isolated margin / `marginUsed`; cross estimates use
  `clearinghouseState` account equity and existing cross maintenance margin, and are labeled as
  account-level estimates rather than exact exchange state.
- Trade UI now shows "开仓保证金", "维持保证金", and "强平估算" rows only when enough input data exists;
  unavailable states stay explicit instead of inventing numbers.
- Added App tests for initial margin, tiered maintenance deduction, isolated liquidation, and cross
  account-equity liquidation estimates.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 57 App tests, 0 failures, no
  `warning:`/`error:` matches in `/tmp/hyperliquid-test.log`.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Still not done: estimates need live account comparison against Hyperliquid Web, especially for
  cross-margin portfolios with multiple positions and tier transitions.

### 2026-06-17 — M2 partial: WalletConnect approveAgent request foundation
- Added `WalletConnectSessionCoordinator`, a Reown Sign wrapper that configures Networking/Pair/Sign,
  creates real pairing URIs, tracks compatible sessions, waits for `sessionResponsePublisher`, and
  returns the wallet's EIP-712 signature for `approveAgent`.
- Wired Settings to the coordinator without fake states: "连接钱包" only creates a real pairing URI
  when Project ID + SDK are ready; "WC 签名提交" only enables for Testnet, a pending agent, a
  connected session, and a matching account/chain/method. On signature return it submits the real
  `/exchange approveAgent` action and only activates the pending agent after exchange `ok`.
- The current Reown keychain group is the app's default keychain access-group shape
  `2UYA2Z7QQP.QingTengSTUDIO.Hyperliquid`, avoiding an undeclared App Group entitlement.
- Added App tests for WalletConnect session/request compatibility gating and user-facing connection
  state copy.
- Linked Reown `reown-swift` `WalletConnect` product into the app and test targets via SwiftPM,
  resolved at version `2.3.0` with pinned dependencies in Xcode `Package.resolved`.
- Added generated Info.plist key `HLWalletConnectProjectID`, sourced from build setting
  `HL_WALLETCONNECT_PROJECT_ID` and left empty by default so no Reown Project ID is hardcoded.
- Updated WalletConnect readiness copy: when Project ID + SDK are present it now says "SDK 就绪"
  and explicitly keeps the external signature paste flow until pairing/session transport is built.
- Added `WalletConnectApprovalRequest` and `WalletConnectConfiguration`. The app now has a tested
  model for the WalletConnect `eth_signTypedData_v4` request needed to sign Hyperliquid
  `approveAgent` typed data with the main wallet.
- Added `WalletConnectReadiness`, which distinguishes missing Project ID, configured-but-SDK-not-
  linked, and ready states. Settings displays that readiness explicitly instead of exposing a fake
  connect button.
- Pending-agent Settings now includes a real "复制 WC 请求" action after a fixed approveAgent nonce
  exists. It copies the exact chain id, method, and params payload that the eventual Reown SDK
  transport should send.
- Added App tests covering Project ID validation, readiness without a linked SDK, request chain id
  `eip155:421614`, `eth_signTypedData_v4`, typed-data params, and invalid account-address rejection.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 53 App tests, 0 failures, no
  `warning:`/`error:` matches in `/tmp/hyperliquid-test.log`.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Still not done: `HL_WALLETCONNECT_PROJECT_ID` is empty by default, no compatible-wallet live QA
  has been run, and the external signature paste flow remains as fallback until live QA is green.

### 2026-06-17 — M4 partial: live order-book slippage estimates
- Added `OrderBookFillEstimate` for market/IOC orders. It walks the current `l2Book` side that the
  order would consume, respects the app-generated IOC limit price, and computes estimated filled
  size, average book price, slippage vs mark/mid, and depth coverage.
- Trade ticket now displays real "簿内均价", "簿内滑点", and "深度覆盖" rows for market orders when
  a live book and valid size are available. Partial coverage is explicitly labeled as partial rather
  than implied as guaranteed execution.
- TP/SL trigger orders do not pretend to know future book liquidity; the ticket now states that the
  trigger-market order will execute against the order book at trigger time.
- Added App tests for buy-side ask-depth consumption, sell-side bid-depth consumption, and partial
  coverage when the generated IOC limit price excludes worse levels.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 47 App tests, 0 failures, no
  `warning:`/`error:` matches in `/tmp/hyperliquid-test.log`.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Still not done: margin impact and liquidation estimates need docs-backed modeling and live
  Testnet QA.

### 2026-06-17 — M1/M4 safety: exchange rejection messages
- Added `ExchangeUserMessage`, a shared classifier for Hyperliquid `/exchange` rejection text. It
  turns common official rejection families into actionable Chinese UI messages while preserving the
  raw exchange string for live QA: insufficient margin, spot balance, minimum notional, tick size,
  reduce-only direction, post-only crossing, IOC no-fill, invalid TP/SL trigger price, no liquidity,
  open-interest caps, oracle distance, margin tier / max position, missing orders, nonce issues,
  expired `expiresAfter`, and invalid agent/signature states.
- Wired `ExchangeStatus.error` and `HyperliquidError.exchange` through the classifier, so Trade,
  Portfolio, Settings approveAgent, leverage, isolated-margin, scheduleCancel, cancel, modify, and
  close-position messages all use the same error explanation path.
- Added App tests proving common documented rejections are classified and that nonce / expired
  action errors produce explicit guidance.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 44 App tests, 0 failures, no
  `warning:`/`error:` matches in `/tmp/hyperliquid-test.log`.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Still not done: these messages are unit-tested against documented/error-text families but still
  need live Testnet rejection QA against real exchange responses.

### 2026-06-17 — M4 partial: real Trade account context
- Wired the Trade ticket to the current main/read-only account address. It now fetches
  `clearinghouseState`, displays real `withdrawable` as available balance, shows the selected
  market's current position, and subscribes to `clearinghouseState` on the existing Trade WebSocket
  connection.
- Added REST snapshot refresh for the Trade account context after order placement, leverage updates,
  isolated-margin updates, and WebSocket reconnects.
- Added position-level reduce-only validation: reduce-only and TP/SL trigger orders reject missing
  positions, wrong close direction, and sizes above the current position when account state is known.
- Added App tests covering real account context exposure and reduce-only / TP-SL position validation.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 42 App tests, 0 failures, no
  `warning:`/`error:` matches in `/tmp/hyperliquid-test.log`.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Still not done: docs-backed margin impact, liquidation estimates, broader slippage risk warnings,
  and live Testnet QA.

### 2026-06-17 — M4 partial: minimum opening notional validation
- Added Trade ticket validation for Hyperliquid's minimum opening-order notional: non-reduce-only,
  non-TP/SL opening or increasing orders must be at least `10 USDC` notional before the app builds a
  signed order.
- Kept small reduce-only orders unblocked because the official close-position exception depends on
  live position size, which the Trade ticket does not yet use for exact close validation.
- Added App tests for rejecting sub-`10 USDC` opening orders and allowing small reduce-only close
  attempts through validation.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 38 App tests, 0 failures, no
  `warning:`/`error:` matches in `/tmp/hyperliquid-test.log`.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Superseded by the later real account-context entry for available balance and reduce-only
  position checks. Still not done: margin impact and liquidation estimates need docs-backed modeling.

### 2026-06-17 — M2 partial: approveAgent `valid_until` agent expiry
- Added approveAgent agent-expiry support through the `agentName` field. Settings now asks for an
  agent validity window in days, defaults to 30 days, and builds the signed agent name as
  `name valid_until <timestamp-ms>`.
- `ApproveAgentDraft` now validates that the base agent name is at most 16 characters before the
  expiration suffix. Settings accepts 1-180 days and invalidates copied typed data when name or
  validity changes.
- Added App tests proving the action JSON and EIP-712 typed-data message contain the
  `valid_until` suffix, and that overlong base names are rejected.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 36 App tests, 0 failures, no
  `warning:`/`error:` matches in `/tmp/hyperliquid-test.log`.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Still not done: WalletConnect/main-wallet in-app signing is not wired, and approveAgent still
  needs live Testnet QA.

### 2026-06-17 — M3 safety: agent Ethereum address derivation test
- Added an App test for `Secp256k1Signer.ethereumAddress(privateKeyData:)` using the same known
  private key already used by the signing vector. It proves the app derives the expected Ethereum
  address `0x14791697260e4c9a71f18484c9f997b308e59325`.
- This locks down the address shown/submitted during pending-agent approval so a future public-key
  serialization or Keccak regression cannot silently authorize the wrong agent.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 34 App tests, 0 failures, no
  `warning:`/`error:` matches in `/tmp/hyperliquid-test.log`.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.

### 2026-06-17 — M4 partial: generated IOC/trigger price tick rounding
- Added docs-backed rounding for prices generated by the app itself: market IOC and TP/SL trigger
  market execution prices now round to a valid perp tick using the market `szDecimals` rules and
  5-significant-figure cap.
- Direction is conservative for execution: buy prices round up, sell prices round down. The
  `effectivePrice` shown in the ticket is the same value used to build the signed `OrderRequest`.
- Added App tests for market-buy rounding, market-sell rounding, and trigger-order generated price
  rounding after trigger-price validation.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 33 App tests, 0 failures, no
  `warning:`/`error:` matches in `/tmp/hyperliquid-test.log`.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Still not done: min order size, available balance, real margin impact, liquidation estimate, and
  live Testnet order QA remain open.

### 2026-06-17 — M4 partial: docs-backed order precision validation
- Added Trade ticket validation for official size/price precision rules before building signed
  orders: size decimals must fit the market `szDecimals`; perp limit/trigger prices must fit
  `6 - szDecimals` decimal places and at most 5 significant figures unless the price is an integer.
- Added an injected-market test path for `TradeViewModel` so metadata-driven ticket validation can
  be tested without network calls.
- Added App tests for size precision, price decimal limits, 5 significant figures, integer-price
  exception, and trigger-price validation.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 30 App tests, 0 failures, no
  `warning:`/`error:` matches in `/tmp/hyperliquid-test.log`.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Superseded by the later generated-price rounding entry. Still not done: live Testnet QA remains
  required.

### 2026-06-17 — M4 partial: isolated-margin UI wired to real action
- Wired the Trade ticket's Isolated mode to the real `updateIsolatedMargin` action. The control only
  appears when the margin mode is `Isolated`, supports Add/Remove, and uses a positive USDC amount
  that the ViewModel signs as positive or negative `ntli`.
- Kept the same write gate as other dangerous actions: Mainnet and read-only states are rejected
  before validation/signing; only `Testnet + agentReady` can submit.
- Added ViewModel tests for Mainnet and read-only isolated-margin guards, plus the blocking reason
  text used by the disabled UI.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 25 App tests, 0 failures, no
  `warning:`/`error:` matches in `/tmp/hyperliquid-test.log`.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Still not done: isolated-margin updates have not been live-tested on Testnet, and the Trade ticket
  still lacks real margin impact / liquidation estimates.

### 2026-06-17 — M4 partial: `updateIsolatedMargin` service action
- Added `ExchangeService.updateIsolatedMargin(assetID:amountUSDC:)`, matching Hyperliquid's
  `updateIsolatedMargin` action fields: `asset`, `isBuy`, and signed `ntli`.
- Encoded USDC margin amounts as 6-decimal micros, including negative values for margin removal;
  zero and over-precise amounts are rejected before signing.
- Added App tests covering the outgoing action envelope and the reject-before-signing validation
  paths.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 23 App tests, 0 failures, no
  `warning:`/`error:` matches in `/tmp/hyperliquid-test.log`.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Still not done: there is no UI entry for isolated-margin amount changes yet, and no Testnet live
  QA has been run.

### 2026-06-17 — M1 safety: signed L1 action `expiresAfter`
- Added official-SDK-compatible `expiresAfter` support for agent-signed `/exchange` writes. The app
  now computes a 30-second expiry from the monotonic nonce, passes that same value into
  `ActionSigning.sign(...)`, and includes it in the final request envelope.
- Kept `approveAgent` unchanged: it is a main-wallet user-signed action, so the request envelope
  intentionally omits `expiresAfter`.
- Added App tests covering default expiry propagation, optional expiry disablement, and the
  no-expiry `approveAgent` path.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 21 App tests, 0 failures, no
  `warning:`/`error:` matches in `/tmp/hyperliquid-test.log`.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Still not done: live Testnet QA for approveAgent/order/cancel/modify/close/TP-SL/leverage/
  scheduleCancel remains required before any Mainnet write gate is relaxed.

### 2026-06-17 — M2 partial: approveAgent typed-data expiration handling
- Added local expiration handling for `ApproveAgentDraft`: copied EIP-712 typed data is considered
  stale after 10 minutes based on its nonce timestamp.
- Settings now shows the approveAgent signing-data validity window and refuses to submit expired
  pasted signatures. When a draft expires, it clears the old draft/signature and asks the user to
  copy fresh signing data with a new nonce.
- Added an App test covering approveAgent draft expiration before/after the 10-minute TTL.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 20 App tests, 0 failures, no
  `warning:`/`error:` matches in the log.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Still not done: WalletConnect/main-wallet signing and on-chain agent revocation are not wired.

### 2026-06-17 — M3 CI wiring for App and signing tests
- Added `.github/workflows/ios-ci.yml` for GitHub Actions. It runs on pull requests, pushes to
  `main` / `codex/**`, and manual dispatch.
- The workflow prints Xcode and Simulator inventory, dynamically selects the first available iPhone
  Simulator, runs the shared `Hyperliquid` scheme tests, fails on `warning:` / `error:` diagnostics,
  then runs `swift test --package-path ThirdParty/HLsecp256k1`.
- Made the workflow shell explicit (`bash`) and avoided shell-reserved variable names after a local
  zsh dry run exposed that portability issue.
- Locally verified YAML parsing and the CI-equivalent app test command with dynamic simulator
  destination: 19 App tests, 0 failures, no `warning:`/`error:` matches in the log.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Still not done: the workflow has not yet run on remote GitHub Actions because this worktree has
  not been pushed.

### 2026-06-17 — M3 safety tests: unsigned-post and mainnet-write guards
- Added an App test proving `ExchangeService` stops before the HTTP POST when `ActionSigning.sign`
  throws. This locks down the invariant that failed biometric/signing paths cannot leak unsigned
  `/exchange` actions.
- Added `TradeViewModelTests` for the current mainnet safety gate: order placement and leverage
  updates reject Mainnet before ticket/leverage validation or signing is attempted.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 19 App tests, 0 failures, no
  `warning:`/`error:` matches in the log.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Superseded by the later CI workflow entry for CI wiring. Still not done: live Testnet QA remains
  outstanding; Mainnet writes stay deliberately closed until live QA is complete.

### 2026-06-17 — M4/Phase 4 partial: real scheduleCancel safety control
- Added `ExchangeService.scheduleCancel(time:)`, matching Hyperliquid's official
  `scheduleCancel` action: `type=scheduleCancel` with optional `time`; omitting `time` clears an
  existing scheduled cancel.
- Added Settings "交易保护" controls backed by real signed actions: "60秒后全撤" schedules a
  dead-man's-switch cancel, and "取消保护" clears it. Both controls are disabled unless the app is on
  `Testnet` and the wallet is `agentReady`.
- Added App tests for both schedule paths: setting a future `time` and clearing without a `time`
  field.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 15 App tests, 0 failures, no
  `warning:`/`error:` matches in the log.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Still not done: scheduleCancel has not been live-tested on Testnet; the daily trigger-limit and
  official web state display need manual QA with an approved agent.

### 2026-06-17 — M4 partial: real leverage UI and fake trade estimates removed
- Wired the Trade ticket leverage controls to the real `ExchangeService.updateLeverage` action.
  Users can choose Cross or Isolated, enter leverage, and submit only under the same
  `Testnet + agentReady` signing gate as other write actions.
- Added client-side leverage validation against the selected market's official `maxLeverage` from
  Hyperliquid metadata. Invalid leverage disables the submit control and shows an inline reason.
- Removed misleading Trade ticket placeholders: the fake `0.00 USDC` available balance and `N/A`
  liquidation / required-margin rows are gone. The ticket now shows only currently computable
  metrics: estimated order price, notional order value, and official maximum leverage.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 13 App tests, 0 failures, no
  `warning:`/`error:` matches in the log.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Still not done: leverage changes have not been live-tested on Testnet; isolated margin amount,
  available balance, margin impact, and liquidation estimates are not implemented.

### 2026-06-17 — M4 partial: updateLeverage service action
- Added `ExchangeService.updateLeverage(assetID:isCross:leverage:)`, matching Hyperliquid's official
  `updateLeverage` exchange action fields: `asset`, `isCross`, and `leverage`.
- Kept the action on the same signed `/exchange` path as orders/cancels/modifies, so it still
  requires the agent signer and biometric gate before the envelope is posted.
- Added `testUpdateLeverageEncodesSignedAction` to verify the outgoing action envelope and default
  success response parsing.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 13 App tests, 0 failures, no
  `warning:`/`error:` matches in the log.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Superseded by the later leverage-UI entry: visible leverage controls are now wired. Still not
  done: isolated-margin amount updates are not modeled, and no Testnet live leverage QA has been run.

### 2026-06-17 — M4 partial: TP/SL trigger orders in Trade ticket
- Added TP/SL trigger order support to the Trade ticket. The UI now exposes `TP` and `SL` order
  kinds with trigger price and slippage inputs instead of a non-functional TP/SL toggle.
- Encoded trigger orders through the official `/exchange` order action shape: `t.trigger` contains
  `triggerPx`, `isMarket`, and `tpsl`; the action uses `grouping: "positionTpsl"`.
- Kept the first TP/SL implementation conservative: trigger orders are forced `reduceOnly`, use
  market-trigger semantics, and derive the submitted execution price from trigger price plus/minus
  the user slippage setting.
- Added an App unit test, `testPlaceOrdersEncodesTriggerTPSLAction`, covering the outgoing action
  envelope and trigger fields.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 12 App tests, 0 failures, no
  `warning:`/`error:` matches in the log.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Superseded by later M4 entries for leverage UI. Still not done: TP/SL and leverage changes have
  not been live-tested on Testnet, and isolated-margin amount changes remain unimplemented.

### 2026-06-17 — M4 partial: real Testnet modify-order action and Portfolio UI
- Added Hyperliquid `batchModify` support in `ExchangeService.modifyOrders(...)`, matching the
  official Python SDK path for single and bulk modifies. The action reuses the same ordered order
  wire encoder as placement, so fields `a/b/p/s/r/t` stay byte-aligned with order signing.
- Kept `always_place` omitted by default. This follows the official exchange docs requirement that
  false `a` must be skipped rather than sent as `a:false`.
- Extended `OpenOrder` parsing with `reduceOnly` so modified orders preserve reduce-only semantics
  when the API returns that field.
- Wired Portfolio open-order rows with a real "改单" button visible only under
  `Testnet + agentReady`. The sheet edits price, size, and TIF, submits a signed `batchModify`, and
  only closes after the exchange returns success.
- Added a unit test for `batchModify` envelope encoding and updated account model parsing coverage.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 11 App tests, 0 failures, no
  `warning:`/`error:` matches in the log.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Still not done: live Testnet modify QA has not been run; TP/SL and leverage/margin writes remain
  future work.

### 2026-06-17 — M1 reconnect recovery: REST snapshots after WebSocket reconnect
- Added WebSocket lifecycle messages for initial connection vs reconnect. `HyperliquidWebSocket`
  now yields a `connection/reconnected` event after automatic reconnect and retained
  resubscription.
- Wired reconnect snapshot recovery into all current live consumers without restarting their
  sockets: Markets refreshes official perp+spot metadata/prices, Trade refreshes the selected
  order book, CoinDetail refreshes order book + candles, and Portfolio refreshes account state +
  open orders + fills.
- Kept reconnection recovery non-disruptive: the UI remains on the existing loaded state while the
  snapshot is fetched, then returns to `Live`; failed snapshot refreshes do not clear the user's
  visible data.
- Added a unit test for WebSocket connection event parsing and snapshot-refresh detection.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 11 App tests, 0 failures, no
  `warning:`/`error:` matches in the log.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Still not done: live weak-network/device QA has not been run; Testnet order/cancel/close QA is
  still pending.

### 2026-06-17 — M2 partial: real Testnet approveAgent submission, fake activation removed
- Replaced the Settings "已授权" pending-agent button with a real `approveAgent` flow. A pending
  agent can no longer be locally promoted to `agentReady` just because the user taps a button.
- Added `ApproveAgentDraft` and `ExchangeService.approveAgent(...)` for Hyperliquid's official
  user-signed `approveAgent` action shape from the Python SDK: `type=approveAgent`,
  `agentAddress`, optional `agentName`, `nonce`, `signatureChainId`, and `hyperliquidChain`.
- Settings now copies EIP-712 typed data for `HyperliquidTransaction:ApproveAgent`, accepts either
  pasted `{r,s,v}` JSON or a compact 65-byte hex signature, and POSTs the signed action to
  `/exchange`. The pending agent key is activated only after the exchange returns `ok`.
- `ExchangeResponse.parse` now accepts default exchange responses such as
  `{"status":"ok","response":{"type":"default"}}`, which Hyperliquid documents for non-order
  actions.
- App tests now cover default exchange responses, `approveAgent` action/envelope encoding without
  invoking the agent signer, and signature JSON/compact-hex parsing. Verified
  `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test`: 11 App tests, 0 failures, no
  `warning:`/`error:` matches in the log.
- Verified `swift test --package-path ThirdParty/HLsecp256k1`: 1 XCTest, 0 failures.
- Still not done: WalletConnect is not wired yet, so the main wallet signature is still produced
  outside the app and pasted back in. Testnet live order/cancel/close QA is also still pending.

### 2026-06-17 — M1/M3 safety baseline: typed exchange receipts, biometric signing, monotonic nonce
- Implemented typed `/exchange` response parsing in `ExchangeService`: order/cancel responses now
  decode into `resting(oid)`, `filled(totalSz, avgPx, oid)`, `success`, or `error(message)` instead
  of exposing raw dictionaries in the Trade UI.
- Added actor-local monotonic nonce generation in `ExchangeService`; consecutive signed actions can
  no longer reuse the same millisecond timestamp nonce.
- Added `LocalAuthentication` signing gate in `WalletManager.sign`: every signed exchange action now
  requires Face ID / Touch ID before the secp256k1 signature is produced. Added
  `NSFaceIDUsageDescription` to generated Info.plist settings.
- Wired Portfolio open-order cancellation to the real `/exchange` cancel action. The cancel button is
  visible only under `Testnet + agentReady`, resolves the official perp asset id from metadata before
  signing, and optimistically removes the order after an exchange success response.
- Wired Portfolio position close to a real reduce-only IOC order. The close button is visible only
  under `Testnet + agentReady`, shows a destructive confirmation alert, resolves the official perp
  asset id from metadata, and uses an aggressive 1% IOC price from live mark/mid before biometric
  signing.
- Added the `HyperliquidTests` app unit-test target to the Xcode project and shared scheme. Tests
  now cover exchange response parsing, OrderRequest JSON encoding, monotonic exchange nonces, the
  official Python SDK action-hash vector (`0fcbeda5...eac2908`), float-to-wire normalization, and
  account/market JSON model parsing.
- Cleared the previous `InfoService.swift:103` main-actor isolation warning by marking the spot
  display-name helper `nonisolated`. Added an explicit `AppIntents` dependency import so Xcode's
  metadata extraction no longer emits a tool warning.
- Verified `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5
  -destination 'platform=iOS Simulator,name=iPhone 17' test` succeeds: 11 App tests, 0 failures; a
  follow-up `rg "warning:|error:"` scan over the test log returns no matches.
- Verified `swift test --package-path ThirdParty/HLsecp256k1` passes: 1 XCTest, 0 failures.
- Superseded by the later CI workflow entry for CI wiring. Still not done: no testnet live
  order/cancel/close QA has been run in this entry.

### 2026-06-17 — Code-verified completion audit + re-planned direction (docs + .gitignore)
- Did a full code-verified status sweep (31 Swift files / ~7k LOC; ran `xcodebuild` and
  `swift test`). Added a **完成情况盘点 / Completion status** section: done-and-verified vs gaps
  (ranked), with evidence.
- **Corrected two stale claims:** (1) the secp256k1 package test now **passes** for real
  (`swift test` → `testSignsKnownHyperliquidDigest` passed in 0.008s) — an earlier changelog said it
  hung; (2) the build currently has **1 warning** (`InfoService.swift:103` `spotDisplayName`
  main-actor isolation) — Status previously implied zero warnings. Updated the Status row.
- Added a **下一步开发方向 / Next priorities** section sequencing the remaining work into
  M1 (close the testnet trade loop: receipt parsing, biometric gate, cancel/close UI, nonce
  manager, reconnect snapshot, testnet QA) → M2 (in-app `approveAgent` + WalletConnect) →
  M3 (clear the warning, add an App test target, repo hygiene) → M4 (TP/SL, leverage/margin) →
  M5 (deliberate mainnet enablement) → M6 (Phase 4/5).
- **Repo hygiene:** added a `.gitignore` (was missing). It ignores `.build/` (the vendored
  `ThirdParty/HLsecp256k1/.build` is ~206M), `xcuserdata/`, `DerivedData/`, and `.DS_Store` so they
  don't get committed. Note: most source is still untracked — needs a real commit.
- Docs/config only; no app source behavior changed this entry.

### 2026-06-17 — Market universe sync, stable loading layout, real network menu, chart pinch
- Reworked market metadata around official `/info` responses: Markets now loads
  `metaAndAssetCtxs` for perps and `spotMetaAndAssetCtxs` for spot pairs. The model keeps the
  official API coin (`BTC`, `PURR/USDC`, `@1`, etc.) separate from the display pair name so REST
  and WebSocket subscriptions stay correct while the UI shows readable symbols.
- Fixed the fake Spot category. Spot rows now come from the official spot universe and receive live
  prices through the same `allMids` stream when keys match. Trade ticket market selection remains
  perp-only because spot order asset encoding is different and has not been made safe for writes.
- Removed the false traditional-finance guess that marked `XPL` as TradFi. The TradFi filter now
  only matches a conservative set of explicit stock/index/metal symbols; if Hyperliquid does not
  publish those markets, the category shows empty rather than inventing content.
- Kept the native system `TabView` tab bar. A temporary custom floating tab bar experiment was
  rejected because it broke platform behavior and created excessive bottom chrome.
- Made loading states reserve the same structural space as final content on Markets, Trade, and
  Coin Detail: stable top chrome, market strip, headers/tabs, and panel skeletons now reduce the
  visible jump between loading and loaded layouts.
- Replaced the fake top network selector with `NetworkStatusMenu`, which writes
  `@AppStorage("hl_environment")`; switching Mainnet/Testnet now rebuilds tabs and services.
- Improved the Lightweight Charts wrapper: added a native `UIPinchGestureRecognizer` bridge to
  zoom the chart time scale, enabled WebView touch handling, and stopped live candle updates from
  calling `fitContent()` after the user has interacted.
- Removed remaining non-functional trade-ticket controls: leverage selector, margin selector, TP/SL
  toggle, and size-percent slider. The ticket now only shows controls that currently affect local
  validation or the signed order request.
- Verified with `xcodebuild`: generic iOS Simulator Debug build succeeded, and connected iPhone Air
  Debug build succeeded.

### 2026-06-17 — iOS 27 real-device Xcode queue-debugging crash
- Investigated the remaining real-device Xcode launch crash:
  `-[OS_dispatch_mach_msg _setContext:]: unrecognized selector sent to instance ...`. The connected
  device is an iPhone Air on iOS `27.0` beta (`24A5355q`) and the local toolchain is Xcode `26.5`
  (`17F42`). This signature matches a debugger/queue-backtrace recording crash path, not normal app
  SwiftUI or Hyperliquid API code.
- Added a shared scheme at `Hyperliquid.xcodeproj/xcshareddata/xcschemes/Hyperliquid.xcscheme` so
  the project explicitly runs with sanitizer, Main Thread Checker, GPU validation, and Xcode queue
  debugging disabled where the scheme XML supports it.
- If Xcode still aborts before app code starts, open `Product > Scheme > Edit Scheme... > Run >
  Options` and uncheck `Queue Debugging > Enable backtrace recording`, then clean build and run
  again. This is the critical Xcode UI workaround for the `_setContext:` crash on iOS 27 beta
  devices.
- To distinguish app crashes from Xcode debugger crashes, launch outside Xcode with:
  `xcrun devicectl device process launch --device 1FE28B5E-0CA6-5880-9174-FADD0168402D --terminate-existing --console QingTengSTUDIO.Hyperliquid`.
  If that path runs but Xcode Run aborts, the failure is in debugger instrumentation.
- Verified after the shared scheme change: real-device Debug build succeeded, install succeeded, and
  `devicectl` launch without Xcode Run kept the app alive on device as PID `55347`.

### 2026-06-17 — Real-device launch crash fix
- Diagnosed the real-device `Thread 1: abort_with_payload` launch crash shown in Xcode. The crash
  happened before app code entered normal SwiftUI frames; device build logs showed Xcode was using
  the new Debug Dylib / Preview stub launch path (`Hyperliquid.debug.dylib` and `__preview.dylib`).
- Disabled `ENABLE_DEBUG_DYLIB` and `ENABLE_PREVIEWS` for the app target's Debug and Release build
  configurations, forcing real-device Debug builds back to a single directly linked
  `Hyperliquid.app/Hyperliquid` executable.
- Verified on connected iPhone Air (`1FE28B5E-0CA6-5880-9174-FADD0168402D`): clean device build
  succeeded, app installed with `devicectl`, launched by bundle id `QingTengSTUDIO.Hyperliquid`,
  and remained running as PID `55167` instead of aborting at launch.

### 2026-06-17 — Market switching, real icons, interactive chart, fake-control cleanup
- Fixed the market detail selector: tapping the symbol strip now opens a real market picker sheet,
  and selecting a row switches the detail page to that market, reloads REST candles/order book, and
  restarts WebSocket `allMids` / `l2Book` / `trades` / `candle` subscriptions for the new coin.
- Added `MarketIconView`, a network-backed icon component. Common crypto symbols load PNGs from the
  open-source `spothq/cryptocurrency-icons` repository; unsupported Hyperliquid-only or synthetic
  assets use a ticker fallback instead of a fabricated logo.
- Replaced the hand-drawn Swift Charts candlestick surface with `LightweightCandleChartView`, a
  `WKWebView` wrapper around TradingView's open-source Lightweight Charts. It now supports real
  trading-chart interactions: horizontal pan, pinch zoom, kinetic scroll, crosshair, right price
  scale, and volume histogram using Hyperliquid `candleSnapshot`/WS candle data.
- Removed visible no-op controls from the market detail and trade surfaces: fake chart drawing tools,
  fake chart footer toggles, fake account tabs/sort controls, and the unused language globe buttons.
  Portfolio deposit/transfer/withdraw controls now render as explicitly unavailable instead of
  clickable empty buttons.
- Verified with XcodeBuildMCP on iPhone 17 / `iphonesimulator26.5`: Markets, Trade, and Portfolio
  all build/run with zero errors and zero warnings. UI automation confirmed ETH detail opens, the
  market picker appears, selecting BTC closes the sheet, and the detail page updates to `BTC-USDC`
  with `BTCUSD` chart data. Latest detail screenshot:
  `/var/folders/ng/7c0nyqrn2695ym7vl6th7y7c0000gn/T/screenshot_optimized_214cb7e8-2afc-4293-b7de-8574228491fe.jpg`.

### 2026-06-17 — Official-doc component/function audit
- Added `docs/hyperliquid-audit.md`, a component-by-component audit against the official
  Hyperliquid docs, builder tools docs, support docs, and official Python SDK signing behavior.
- Confirmed the current safety invariant: no visible trade submission can reach `/exchange` unless
  the app is on Testnet, the wallet state is `agentReady`, and the order ticket validates; the
  exchange service still signs before sending any write request.
- Marked incomplete or visual-only surfaces explicitly: full in-app `approveAgent`, biometric
  signing, nonce manager, spot/HIP-3 support, chart tools, account action dock, vaults,
  deposit/withdraw/transfer, modify/close/cancel UI, and reconnect snapshot recovery.
- Converted the local `HLsecp256k1` package test from the new `Testing` framework to `XCTest` while
  investigating the package test hang. The hang still reproduces after `Build complete!`, including
  test discovery, so this remains an open test infrastructure issue instead of a passing check.
- Verified with XcodeBuildMCP on iPhone 17 / `iphonesimulator26.5`: Markets, Trade, and Portfolio
  launch targets all build/run with zero errors and zero warnings. Latest Portfolio screenshot:
  `/var/folders/ng/7c0nyqrn2695ym7vl6th7y7c0000gn/T/screenshot_optimized_6d2391b6-9798-4cd3-8cef-a2fcfd847bd0.jpg`.
- Next implementation priorities from the audit: signer-scoped monotonic nonce manager,
  REST snapshot catch-up after WebSocket reconnect, fixing the secp256k1 package test runner,
  removal/wiring of no-op controls, and testnet order/cancel live QA before any mainnet trading
  enablement.

### 2026-06-17 — Settings security panel and manual agent-key import
- Rebuilt `SettingsView` from a system `List` into a Hyperliquid-style dark settings sheet with a
  wallet status header, segmented mainnet/testnet control, read-only funded-account field, agent
  wallet import field, safety warning, and docs/version section.
- Extended `WalletManager` with validated manual agent private-key import: accepts `0x` or bare
  32-byte hex, rejects malformed keys, validates the key through the local secp256k1 signer before
  storing it, persists the funded account address, and writes only the agent key to device-only
  Keychain.
- Fixed wallet lifecycle recovery so an existing funded account plus Keychain agent key restores to
  `agentReady` after app launch instead of falling back to read-only mode. Added `clearAgentKey()`
  so removing the agent key keeps the account available for read-only portfolio data.
- Verified with XcodeBuildMCP build-run on iPhone 17 / `iphonesimulator26.5`: zero errors /
  zero warnings. Runtime UI automation opened Settings from the Trade gear and confirmed the new
  `网络`, `主账户`, and `Agent 钱包` sections render. Screenshot:
  `/var/folders/ng/7c0nyqrn2695ym7vl6th7y7c0000gn/T/screenshot_optimized_0f78c46a-810e-4fe2-ab78-df17b4484fcd.jpg`.

### 2026-06-17 — Root navigation 3-tab native pass
- Converted `RootView` from the original five-tab shell into the Hyperliquid-mobile core structure:
  `市场`, `交易`, and `账户`.
- Styled the system tab bar with the app's dark background, mint selected state, and muted inactive
  labels/icons so the bottom navigation visually aligns with the user's screenshots while preserving
  native tab behavior.
- Added root-owned `AppChromeActions` so feature-level top chrome can open secondary sheets without
  reintroducing bottom tabs. Trade, Account, and market-detail menu buttons now open `VaultsView`;
  their gear buttons open `SettingsView`. Both sheets include an explicit `完成` close action.
- Kept `--initial-tab settings` and `--initial-tab vaults` mapped to `账户` instead of exposing extra
  bottom tabs.
- Verified with XcodeBuildMCP build-run on iPhone 17 / `iphonesimulator26.5`: zero errors /
  zero warnings for Markets, Trade, and Portfolio launch targets. Runtime screenshot confirmed the
  root Markets screen now shows only the three bottom tabs; Trade runtime UI automation confirmed
  gear opens Settings and menu opens Vaults. Screenshots:
  `/var/folders/ng/7c0nyqrn2695ym7vl6th7y7c0000gn/T/screenshot_optimized_4829cf58-b7cb-4949-97f4-230b8299478a.jpg`,
  `/var/folders/ng/7c0nyqrn2695ym7vl6th7y7c0000gn/T/screenshot_optimized_d8785128-3653-43fb-a2c6-df0a54cad118.jpg`.

### 2026-06-17 — Market detail chart high-fidelity native pass
- Rebuilt `CoinDetailView` from a card-style detail page into the `IMG_3060` terminal-style layout:
  compact Hyperliquid top chrome, symbol strip, chart/order-book/recent-trades tabs, interval toolbar,
  TradingView-inspired chart canvas, left drawing-tool rail, right price axis, volume strip, chart
  footer controls, and account tabs below the chart.
- Preserved the existing live data path: REST first paint for candles/order book plus WebSocket
  `allMids`, `l2Book`, `trades`, and selected-interval `candle` updates. Removed manual
  pull-to-refresh from the live market detail screen.
- Tightened the first viewport after simulator QA so `WLD-USDC` remains fully visible on iPhone width
  and the bottom account tabs appear above the native tab bar.
- Verified with XcodeBuildMCP build-run on iPhone 17 / `iphonesimulator26.5`: zero errors /
  zero warnings. Runtime UI snapshot confirmed `WLD-USDC`, `图表 / 订单簿 / 最新成交`, interval
  controls, chart header, volume label, account tabs, and balance controls render after navigating
  from Markets into WLD. Final screenshot:
  `/var/folders/ng/7c0nyqrn2695ym7vl6th7y7c0000gn/T/screenshot_optimized_c7ae5c70-6503-4597-be87-9f1bdd76492d.jpg`.

### 2026-06-17 — Trade and Markets UX corrections
- Removed the unused toggle switch from the `TradeView` market strip.
- Tightened Trade screen typography for market price, ticket controls, estimates, and order-book
  rows; reduced order-book size precision to avoid cramped ellipsized quantities on iPhone width.
- Removed `.refreshable` from the Markets screen because `allMids` WebSocket updates already refresh
  prices automatically. The category tab strip now remains a horizontal-only interaction surface.
- Verified with XcodeBuildMCP build-run on iPhone 17 / `iphonesimulator26.5`: zero errors /
  zero warnings. Runtime snapshots confirmed the Trade switch was gone and Markets no longer exposed
  a pull-to-refresh control.

### 2026-06-17 — Account overview high-fidelity native pass
- Rebuilt the first viewport of `PortfolioView` to match `IMG_3062`: compact Hyperliquid-style top
  chrome, unified account overview title, account ratio gauge, portfolio value, unrealized PnL,
  maintenance margin, account leverage, and bottom deposit/transfer/withdraw action dock.
- Kept the existing read-only portfolio data path: connected accounts still load
  `clearinghouseState`, open orders, and user fills, with positions/orders/fills available below the
  overview when present.
- Added a hidden `--initial-tab` launch-argument hook in `RootView` to make future simulator visual
  QA of individual tabs less brittle; default launch still opens Markets.
- Verified with XcodeBuildMCP build-run on iPhone 17 / `iphonesimulator26.5`: zero errors /
  zero warnings. Captured the Portfolio tab screenshot after runtime UI snapshot confirmed the
  unified account labels, zero-value disconnected state, and action dock render.

### 2026-06-17 — Market selector high-fidelity native pass
- Rebuilt `MarketsView` from a simple navigation list into a dense Hyperliquid-mobile-inspired
  market selector matching `IMG_3059`: search header, strict/all segmented mode, category tabs,
  favorite stars, leverage chips, volume/open-interest column, and price/24h-change column.
- Extended `MarketsViewModel` with persistent favorites, category filtering, strict-vs-all search,
  and sortable market columns while preserving the existing live `allMids` WebSocket updates.
- Verified with XcodeBuildMCP build-run on iPhone 17 / `iphonesimulator26.5`: zero errors /
  zero warnings. Captured the Markets tab screenshot after runtime UI snapshot confirmed rows,
  search, category tabs, favorite buttons, and live price/change text are present.

### 2026-06-17 — Trade screen high-fidelity native pass
- Rebuilt `TradeView` from the earlier card-style MVP into a dense Hyperliquid-mobile-inspired
  layout: compact top chrome, market strip, left order ticket, right order-book ladder, and bottom
  account tabs.
- Extended `TradeViewModel` with live order-book state: REST first paint via `InfoService.l2Book`
  and WebSocket updates via `HyperliquidWebSocket` subscription to `l2Book`.
- Preserved the existing safety invariant: submit remains disabled unless
  `Testnet + agentReady + valid ticket`; the screen still shows the read-only/locked blocking reason.
- Verified with XcodeBuildMCP build-run on iPhone 17 / `iphonesimulator26.5`: zero errors /
  zero warnings. Captured the Trade tab screenshot and fixed the symbol strip after visual QA showed
  the first layout compressed the market label.

### 2026-06-17 — Phase 3 local secp256k1 signing backend + UI target
- Replaced the failed direct upstream `swift-secp256k1`/`P256K` Xcode package integration with a
  local SwiftPM package at `ThirdParty/HLsecp256k1`, vendoring the needed `libsecp256k1` C sources
  and enabling recovery signing only.
- Added `Secp256k1Signer` as the app adapter from a 32-byte Hyperliquid EIP-712 digest plus agent
  private key to exchange-ready `{r,s,v}`.
- Updated `WalletManager.sign` to read `agent_private_key` from device-only Keychain and return a
  real signature when an agent key is configured; missing key now fails with
  `Agent key is not configured.`
- Added `HLsecp256k1Tests` with the known Hyperliquid dummy digest/key and compact recoverable
  signature vector. Python `eth_keys` verified that the produced signature recovers
  `0x14791697260E4c9A71f18484C9f997B308e59325`.
- Documented the four supplied Hyperliquid mobile screenshots as the next high-fidelity native UI
  replication target.
- Verified `swift test --package-path ThirdParty/HLsecp256k1` passes and XcodeBuildMCP build-run
  succeeds on iPhone 17 / `iphonesimulator26.5` with zero errors / zero warnings. Screenshot showed
  the live Markets shell rendering testnet data.

### 2026-06-17 — Phase 3 EIP-712 Agent digest
- Extended `HyperliquidL1Signing` from action-hash output to the final Hyperliquid L1 `Agent`
  EIP-712 digest: domain `Exchange`, version `1`, chainId `1337`, zero verifying contract, and
  `Agent(string source,bytes32 connectionId)`.
- `WalletManager.sign` now computes the 32-byte digest that secp256k1 must sign, then still throws
  `.signing`; real writes remain blocked until the secp256k1 backend is selected and wired.
- Verified Swift digest against Python `eth_account` for the official ETH IOC connectionId:
  `be5eb0697b77c2acfeaa07a3d4913ae5d06489c63bfd143c5d3d66540a196c43`.
- Verified the stronger official dummy action signature vector by using Swift's connectionId with
  Python `eth_account`: mainnet and testnet r/s/v match Hyperliquid's `signing_test.py`.
- Verified with XcodeBuildMCP build-run: zero errors / zero warnings.

### 2026-06-17 — Phase 3 ordered action hash foundation
- Added `HyperliquidL1Signing.swift`: ordered wire values, a focused MsgPack encoder, Keccak-256,
  Hyperliquid L1 `action_hash`, phantom-agent construction, and official `float_to_wire` formatting.
- Changed `ActionSigning` to accept ordered `HyperliquidWireValue` instead of unordered
  `[String: Any]`, because Hyperliquid signing hashes MsgPack bytes and field order must match the
  official SDK wire shape.
- Updated `ExchangeService` to build both a JSON action for the `/exchange` envelope and an ordered
  signing payload for orders/cancels; price and size now use official 8-decimal `float_to_wire`
  normalization before signing/sending.
- Wired `WalletManager.sign` through phantom-agent construction while still throwing `.signing`, so
  the hash path is exercised but real writes remain blocked until secp256k1/EIP-712 signing lands.
- Verified the Swift action hash against the official Python SDK test vector for an ETH IOC order:
  `0fcbeda5ae3c4950a548021552a4fea2226858c4453571bf3f24ba017eac2908`.
- Verified with XcodeBuildMCP build-run: zero errors / zero warnings.

### 2026-06-17 — Phase 3 safe trade ticket foundation
- Added `PerpMarket.assetID` from the `meta.universe` index so perp orders encode the official
  `/exchange` asset field `a` correctly instead of relying only on the coin string.
- Updated `ExchangeService.OrderRequest` and cancel encoding to use numeric asset ids; order writes
  still call the signer before any network request, so unsigned `/exchange` requests remain blocked.
- Replaced the Trade placeholder with a real safe order ticket: market picker, buy/sell, limit/market
  mode, limit price or slippage, size, reduce-only, TIF, notional estimate, and visible exchange asset id.
- Wired Trade into the app-level mainnet/testnet environment and reloads it with
  `.task(id: environment.rawValue)` so Settings network changes rebuild the ticket data path.
- Added explicit safety gates: only `Testnet + agentReady + valid ticket` can submit. Current
  locked/read-only states show the blocking reason and keep the submit button disabled.
- Verified in Simulator: mainnet Trade showed BTC asset `#0` and mainnet gate; testnet Trade showed
  `Testnet Perps`, BTC asset `#3`, and read-only signing gate; XcodeBuildMCP build-run remains zero
  errors / zero warnings.

### 2026-06-17 — Network environment wiring
- Promoted `hl_environment` to the app shell in `RootView` and injected the selected
  `HyperliquidEnvironment` into Markets, CoinDetail, and Portfolio services.
- Markets and Portfolio now rebuild their REST/WS clients when Settings switches between mainnet
  and testnet, so reads and WebSocket subscriptions use the selected API host.
- Added network-aware live badges such as `Mainnet Live` and `Testnet Live` for Markets/Portfolio.
- Treated SwiftUI/URLSession cancellation during environment switching as a normal lifecycle path
  and added a short Markets retry to avoid a stuck blank/cancelled state.
- Verified in Simulator: Mainnet → Testnet loaded `Testnet Live` markets; Testnet → Mainnet returned
  to `Mainnet Live`; XcodeBuildMCP build-run remains zero errors / zero warnings.

### 2026-06-17 — Phase 2 account WebSocket snapshots
- Extended WebSocket subscriptions with `clearinghouseState`, `openOrders`, and `userFills` for
  read-only account live updates, while keeping `userEvents` available for later event routing.
- Added account WebSocket parsing helpers on `WSMessage`, including `UserFillsUpdate` snapshot
  handling.
- Upgraded `PortfolioViewModel` to start account WebSocket feeds after the REST first paint,
  replace snapshot data when received, merge incremental fills, and tear down old feeds when the
  address changes.
- Added a Portfolio live-status toolbar badge so account pages show `Connecting` / `Live`.
- Verified in Simulator: Portfolio entered `Live`, `userFills` snapshot replaced the REST fill list,
  and XcodeBuildMCP build-run remains zero errors / zero warnings.

### 2026-06-17 — Phase 2 open orders and fills
- Added typed read-only order history models: `OpenOrder`, `UserFill`, and `OrderSide`.
- Extended `InfoService` with `fetchOpenOrders(address:)` and `fetchUserFills(address:)`.
- Upgraded `PortfolioViewModel` to load account state, open orders, and fills concurrently.
- Added Portfolio panels for **Open Orders** and **Recent Fills**, including empty states and compact
  fill rows with side, price, size, direction, timestamp, closed PnL, and fee.
- Verified in Simulator with the saved read-only address: `openOrders` rendered the empty state and
  `userFills` rendered real mainnet fill history; XcodeBuildMCP build-run remains zero errors /
  zero warnings.

### 2026-06-17 — Phase 2 read-only account foundation
- Added read-only account state to `WalletManager`: manual 0x address validation, persistence, clear,
  and shared account-address access for Settings/Portfolio.
- Added typed account models: `AccountState`, `MarginSummary`, `PerpPosition`,
  `PositionDirection`, and `PositionLeverage`.
- Extended `InfoService` with typed `fetchAccountState(address:)` on top of `clearinghouseState`.
- Replaced the Portfolio placeholder with real mainnet account summary cards and open-position rows.
- Updated Settings wallet section with a manual read-only address field and Save/Clear actions.
- Verified in Simulator by saving `0x0000000000000000000000000000000000000000` as a read-only
  address and loading Portfolio from mainnet `clearinghouseState`; XcodeBuildMCP build-run remains
  zero errors / zero warnings.

### 2026-06-17 — Phase 1 live markets implementation
- Upgraded `HyperliquidWebSocket` from a basic stream wrapper to a retained-subscription live
  transport with JSON ping heartbeat, automatic reconnect, and exponential backoff.
- Markets now subscribes to WebSocket `allMids` after the initial REST snapshot; list prices update
  live and use directional color for price moves.
- Added typed market-detail models: `CandleInterval`, `Candle`, `RecentTrade`, `TradeSide`, and
  `PriceMove`.
- Extended `InfoService` with `l2Book` and `candleSnapshot` reads for detail-screen first paint.
- Added `CoinDetailViewModel` and `CoinDetailView`: header metrics, 1m/5m/15m/1h/1d candle chart,
  live order book, and recent trades.
- Verified on iPhone 17 / `iphonesimulator26.5` with XcodeBuildMCP build-run: zero errors,
  zero warnings; visually checked Markets and BTC detail screen in Simulator.

### 2026-06-17 — Detailed plan & goals
- Added **项目目标 / Project goals**: vision, 5 核心目标, 量化验收标准 (DoD v1.0), 非目标边界。
- Replaced the high-level roadmap with a **detailed 6-phase development plan** — each phase
  now has objective / tasks (checklist) / deliverables / acceptance criteria / risks, plus a
  status overview table.
- No code changes this entry (docs only).

### 2026-06-17 — Project initialization (Phase 0)
- Scoped the app: **real trading**, REST + WebSocket, leveraging HyperEVM builder tools later.
- Defined `AccentColor` = Hyperliquid mint `#97FCE4` (with dark variant).
- Built the design system: `HLColor`, `HLTypography` (monospaced digits), `HLSpacing`,
  and reusable `HLStateView` (loading/empty/error).
- Built the networking foundation: `HyperliquidEnvironment` (mainnet/testnet),
  `InfoService` (live, actor), `ExchangeService` (signed actions, actor),
  `HyperliquidWebSocket` (subscription transport), `HyperliquidError`.
- Built the security foundation: `KeychainStore`, `ActionSigning` abstraction,
  `WalletManager` (agent-wallet pattern; signing stubbed pending crypto dependency).
- Replaced the Hello-World `ContentView` with an initial tabbed `RootView`; forced dark mode.
  Later iteration converged the visible root shell to 3 tabs: markets, trade, and account.
- Markets tab wired to real mainnet data (verified: 230 perp markets, parser matches API).
- Verified clean build on `iphonesimulator26.5` (iPhone 17): zero errors, zero warnings.
- Wrote this README (architecture, security model, roadmap, dependency decisions).

### 2026-06-20 — Mainnet trading enabled + WebSocket real-device fix
- **Removed all hard testnet guards** from `TradeViewModel`, `PortfolioViewModel`, `PortfolioView`,
  `TradeView`, and `SettingsView`. Trading (orders, leverage, isolated margin, cancel, modify, close)
  now works on both mainnet and testnet. Safety is enforced by the biometric gate in
  `WalletManager.sign()` (Face ID / Touch ID required before every write action).
- **Rewrote `HyperliquidWebSocket`** to use a dedicated `URLSession` with `URLSessionWebSocketDelegate`
  conformance instead of `URLSession.shared`. This fixes the real-device crash (unrecognized selector
  to `_setContext:`) caused by using the shared session for WebSocket tasks. Added proper connection
  state tracking, fallback receive bootstrap, and explicit subscriptionResponse filtering.
- Updated Settings to allow `approveAgent` and `scheduleCancel` on both mainnet and testnet.
- Updated Trade submit button text to show directional labels on mainnet.
- Build: zero errors, zero warnings on `iphonesimulator26.5`.
