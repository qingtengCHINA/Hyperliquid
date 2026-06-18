# Hyperliquid iOS Component & API Audit

Date: 2026-06-17

This audit checks the current native iOS app against the local implementation and Hyperliquid's official docs. Status labels:

- `PASS`: implementation matches the documented behavior and has been build/runtime checked.
- `PARTIAL`: core path exists, but documented edge cases, recovery, or product behavior are incomplete.
- `VISUAL ONLY`: UI is present, but no real action or API wiring exists.
- `NOT IMPLEMENTED`: required capability is absent.
- `NEEDS LIVE TEST`: code exists but must be tested against a real/testnet account or active market condition.
- `BLOCKED`: cannot be completed without an external capability such as main-wallet signing.

## Official References

- Hyperliquid docs root: https://hyperliquid.gitbook.io/hyperliquid-docs
- API overview: https://hyperliquid.gitbook.io/hyperliquid-docs/for-developers/api
- Info endpoint: https://hyperliquid.gitbook.io/hyperliquid-docs/for-developers/api/info-endpoint
- Exchange endpoint: https://hyperliquid.gitbook.io/hyperliquid-docs/for-developers/api/exchange-endpoint
- WebSocket: https://hyperliquid.gitbook.io/hyperliquid-docs/for-developers/api/websocket
- Nonces and API wallets: https://hyperliquid.gitbook.io/hyperliquid-docs/for-developers/api/nonces-and-api-wallets
- Builder tools: https://hyperliquid.gitbook.io/hyperliquid-docs/builder-tools
- Support: https://hyperliquid.gitbook.io/hyperliquid-docs/support
- Official Python SDK, `approve_agent`: https://github.com/hyperliquid-dex/hyperliquid-python-sdk/blob/master/hyperliquid/exchange.py
- Official Python SDK signing helpers: https://github.com/hyperliquid-dex/hyperliquid-python-sdk/blob/master/hyperliquid/utils/signing.py

## Executive Findings

1. The app is not complete enough to claim a full Hyperliquid clone. The primary read-only market and account paths are usable, and the trade screen has a high-fidelity native shell, but some secondary surfaces remain unavailable until their APIs are modeled.
2. The write path is correctly safety-gated today: real order submission requires `Testnet + agentReady + valid ticket`, and `ExchangeService` signs before it sends `/exchange`.
3. Full WalletConnect-based `approveAgent` transport is code-wired but not live-verified. The current generated pending-agent flow supports a real Testnet external-signature submit path: copy EIP-712 typed data, paste `{r,s,v}`, submit `/exchange`, then activate only on `ok`. Reown `WalletConnect` is linked, Settings can create a real pairing URI, track a compatible session, request `eth_signTypedData_v4`, parse the returned signature, and submit `approveAgent`; `HL_WALLETCONNECT_PROJECT_ID` is still empty by default and compatible-wallet live QA is still missing.
4. WebSocket reconnect, heartbeat, retained subscriptions, and REST snapshot recovery now exist for
   Markets, Trade book, CoinDetail, and Portfolio. This still needs weak-network/live-device QA.
5. `ExchangeService` now uses an actor-local monotonic nonce for write actions and includes the
   same 30-second `expiresAfter` value in agent-signed action signatures and `/exchange` envelopes,
   matching the official SDK's expiry semantics. It still needs live signer/account QA.
6. Spot writes, HIP-3 builder-deployed perps, vault actions, transfers, deposits, withdrawals, and
   TWAP are not implemented. Modify is wired through `batchModify`; `updateLeverage` and
   `updateIsolatedMargin` are wired through the Trade ticket; `scheduleCancel` is wired through
   Settings; TP/SL trigger-market reduce-only orders are encoded through the official trigger order
   shape. Trade risk estimates now use official margin tiers and account context, but all write
   actions and risk estimates still need Testnet/live-account QA.

## Component Inventory

| Area | Files | Current Status | Notes |
|---|---|---:|---|
| App shell | `Hyperliquid/App/RootView.swift`, `Hyperliquid/App/AppChromeActions.swift` | `PASS` | Three native tabs match the requested mobile structure: Markets, Trade, Account. Settings is the only secondary sheet. Placeholder Vaults is no longer routed from visible chrome. |
| Design system | `Hyperliquid/DesignSystem/*` | `PASS` | Dark surfaces, mint brand color, spacing/type/state components exist. Needs accessibility audit later. |
| Environments | `Hyperliquid/Core/Networking/HyperliquidEnvironment.swift` | `PASS` | Mainnet/testnet API, exchange, websocket, and EVM URLs are modeled. |
| Info reads | `Hyperliquid/Core/Networking/InfoService.swift` | `PARTIAL` | Implements documented read-only perps/account calls. Spot, vaults, user rate limits, delegation, subaccounts, and many info types are not modeled. |
| WebSocket | `Hyperliquid/Core/Networking/HyperliquidWebSocket.swift` | `PARTIAL / NEEDS LIVE TEST` | Subscribe/unsubscribe, retained subscriptions, ping, reconnect, and lifecycle events exist. Consumers refresh REST snapshots after reconnect. Markets, CoinDetail, Trade, and Portfolio reconnect refresh paths are covered by App tests. Connection readiness is emitted only after a successful WebSocket send/receive; failures emit a typed event and detailed URL/domain/code diagnostics. Live weak-network QA remains required. |
| Exchange writes | `Hyperliquid/Core/Networking/ExchangeService.swift`, `ExchangeUserMessage.swift` | `PARTIAL / NEEDS LIVE TEST` | Order, trigger TP/SL, cancel, batch modify, update leverage, update isolated margin, schedule cancel, close-via-reduce-only-order, and Testnet `approveAgent` submit builders exist. Agent-signed writes include `expiresAfter`; user-signed `approveAgent` omits it. Exchange rejections are classified into actionable UI messages while preserving raw text. No testnet real order/cancel/modify/leverage/schedule-cancel/close/TP-SL validation yet. |
| L1 signing | `Hyperliquid/Core/Security/HyperliquidL1Signing.swift` | `PASS / NEEDS LIVE TEST` | Ordered MsgPack, action hash, phantom agent, EIP-712 digest exist and were previously vector-checked. Needs automated tests kept green. |
| secp256k1 | `ThirdParty/HLsecp256k1/*`, `Secp256k1Signer.swift` | `PASS` | Local signing and address derivation exist. `swift test --package-path ThirdParty/HLsecp256k1` passes the known Hyperliquid digest signing XCTest. |
| Keychain | `Hyperliquid/Core/Security/KeychainStore.swift`, `WalletManager.swift` | `PARTIAL` | Device-only Keychain for agent key exists. Signing now requires Face ID / Touch ID. Secure Enclave is still future work. |
| Wallet state | `WalletManager.swift`, `SettingsView.swift`, `WalletConnectApprovalRequest.swift`, `WalletConnectSessionCoordinator.swift` | `PARTIAL / NEEDS LIVE TEST` | Read-only account, agent import, pending agent generation, Testnet external-signature `approveAgent` submit, copied typed-data expiration, `valid_until` agent expiry, WalletConnect request modeling, Reown Sign configuration, pairing URI creation, session tracking, EIP-712 request/response waiting, and signed approveAgent submission exist. Needs real Project ID and compatible-wallet live QA. |
| Markets | `MarketsView.swift`, `MarketsViewModel.swift` | `PARTIAL` | Perp + spot market browsing now comes from official `metaAndAssetCtxs` and `spotMetaAndAssetCtxs`; live mids update both where official keys match. HIP-3/dex-specific grouping is still not modeled. |
| Coin detail | `CoinDetailView.swift`, `CoinDetailViewModel.swift` | `PARTIAL` | REST first paint and WS allMids/l2Book/trades/candle exist. Market switching now reloads detail data. Chart uses TradingView Lightweight Charts via WKWebView plus native pinch-to-time-scale zoom; advanced drawing tools are intentionally not shown until implemented. |
| Trade | `TradeView.swift`, `TradeViewModel.swift` | `PARTIAL / NEEDS LIVE TEST` | Ticket, live book, validation, signed testnet submission path, TP/SL trigger-market reduce-only orders, Testnet-gated leverage updates, and Isolated-mode margin add/remove exist. The ticket now reads real `clearinghouseState.withdrawable` and selected-market position context, parses official `marginTables`, and shows opening-margin, maintenance-margin, and liquidation estimates. Needs live account comparison against Hyperliquid Web. |
| Portfolio | `PortfolioView.swift`, `PortfolioViewModel.swift` | `PARTIAL / NEEDS LIVE TEST` | Read-only account state, orders, fills, WS user streams, and gated cancel/modify/close writes exist. Deposit/transfer/withdraw are shown as non-clickable unavailable states, not fake actions. |
| Settings / network chrome | `SettingsView.swift`, `AppChromeActions.swift` | `PARTIAL / NEEDS LIVE TEST` | Network switching, wallet setup, approveAgent external-signature submission with 10-minute typed-data TTL and 1-180 day `valid_until` agent expiry, WalletConnect readiness/session display, real pairing creation, copied WC request, WC signature submit, and Testnet-gated scheduleCancel controls exist. Needs Project ID configuration and live wallet QA. |
| Vaults | `VaultsView.swift` | `NOT IMPLEMENTED / NOT EXPOSED` | Placeholder file remains dormant, but no visible app entry point routes to it until real vault list, deposit, withdraw, and performance data are modeled. |

## Docs-Backed API Checks

### `/info` Read-Only Calls

| Documented capability | Current implementation | Status | Notes |
|---|---|---:|---|
| `metaAndAssetCtxs` | `InfoService.fetchPerpMarkets()` | `PASS` | Perp universe index is saved as `PerpMarket.assetID`, which is required for exchange action field `a`; `marginTableId` and `marginTables` are also parsed for Trade risk estimates. |
| `spotMetaAndAssetCtxs` | `InfoService.fetchSpotMarkets()`, `fetchMarkets()` | `PARTIAL` | Spot market browser is implemented with official API coins such as `PURR/USDC` and `@index`; spot writes remain intentionally blocked until safe asset encoding and ticket support are implemented. |
| `allMids` | `InfoService.fetchAllMids()`, WS `allMids` parser | `PASS` | Markets and detail price updates use this. |
| `l2Book` | `InfoService.fetchOrderBook(coin:)`, WS parser | `PASS` | Used by Trade and Coin Detail. |
| `candleSnapshot` | `InfoService.fetchCandles(...)` | `PASS` | Used for initial chart candles. |
| `trades` | WS parser only | `PARTIAL` | Detail page receives recent trades through WS. A REST fallback/snapshot path should be added if supported/needed. |
| `clearinghouseState` | `fetchAccountState`, `fetchClearinghouseState` | `PASS` | Must always use master/subaccount address, not agent address. Current UI asks for main/funded account address. |
| `openOrders` | `fetchOpenOrders` and WS parser | `PASS` | Read-only account list exists. |
| `userFills` | `fetchUserFills` and WS parser | `PASS` | Snapshot vs incremental merge is handled. |
| Spot metadata / spot market reads | `fetchSpotMarkets()` | `PARTIAL` | Market browsing is wired. Account balances, spot order tickets, and spot write actions are not wired. |
| Vault reads | None | `NOT IMPLEMENTED` | No visible vault UI is exposed until the real API and UX are modeled. |
| Subaccounts / builder-deployed assets | None | `NOT IMPLEMENTED` | Needed for advanced account support. |

### WebSocket

| Documented behavior | Current implementation | Status | Notes |
|---|---|---:|---|
| Connect to mainnet/testnet WS URLs | `HyperliquidEnvironment.webSocketURL` | `PASS` | Correct endpoints are modeled. Local handshake check on 2026-06-18 returned `101 Switching Protocols` for both mainnet and testnet. |
| Subscribe to public market streams | `allMids`, `l2Book`, `trades`, `candle` | `PASS` | Used by Markets, Trade, Detail. |
| Subscribe to user streams | `clearinghouseState`, `openOrders`, `userFills`, `userEvents` enum cases | `PARTIAL` | `clearinghouseState` is consumed by Portfolio and Trade account context; `openOrders` and `userFills` are consumed by Portfolio. `userEvents` is defined but not routed. |
| Graceful disconnect/reconnect | retained subscriptions + exponential backoff + REST snapshot catch-up | `PARTIAL / NEEDS LIVE TEST` | Markets, Trade book, CoinDetail, and Portfolio refresh snapshots after reconnect. App tests now cover all four reconnect snapshot refresh paths; failure events drive visible offline state and diagnostics; weak-network/live-device QA remains required. |
| Server ping/pong/keepalive handling | sends `{"method":"ping"}` every 20s | `PARTIAL` | Needs live verification under idle/weak network conditions. |

### `/exchange` Signed Writes

| Documented action family | Current implementation | Status | Notes |
|---|---|---:|---|
| Perp order action | `ExchangeService.placeOrders` | `PARTIAL / NEEDS LIVE TEST` | Encodes `type=order`, `orders`, `grouping`, and signs. No testnet execution proof yet. |
| Cancel action | `ExchangeService.cancelOrders`, Portfolio open-order rows | `PARTIAL / NEEDS LIVE TEST` | Builder and gated UI exist; no live testnet cancel proof yet. |
| Modify / batch modify | `ExchangeService.modifyOrders`, Portfolio open-order rows | `PARTIAL / NEEDS LIVE TEST` | Uses official-SDK-style `batchModify` with gated Portfolio UI. No live Testnet modify proof yet. |
| Close position | Portfolio close button via reduce-only IOC order | `PARTIAL / NEEDS LIVE TEST` | Dedicated gated UI exists; no live testnet close proof yet. |
| Leverage update | `TradeViewModel.updateLeverage(...)` + `ExchangeService.updateLeverage(assetID:isCross:leverage:)` | `PARTIAL / NEEDS LIVE TEST` | Trade UI submits signed `updateLeverage` under `Testnet + agentReady` and validates against official max leverage. No Testnet live validation yet. |
| Isolated margin amount | `TradeViewModel.updateIsolatedMargin(...)` + `ExchangeService.updateIsolatedMargin(assetID:amountUSDC:)` | `PARTIAL / NEEDS LIVE TEST` | Trade UI appears only in Isolated mode and submits Add/Remove through signed `ntli`; Mainnet/read-only paths reject before validation/signing. No Testnet live validation yet. |
| TP/SL | `TradeViewModel` builds reduce-only trigger-market orders via `t.trigger`; `ExchangeService` encodes `triggerPx`, `isMarket`, and `tpsl` with `positionTpsl` grouping | `PARTIAL / NEEDS LIVE TEST` | Unit-tested action shape exists. Needs live Testnet validation against official web behavior and rejection/error handling. |
| Transfers / withdraw | Non-clickable unavailable states | `PASS / NOT IMPLEMENTED` | Funding controls are visibly marked "未接入" and have no action handler; real transfers/withdrawals still need separate API modeling. |
| Vault deposit/withdraw | Placeholder | `NOT IMPLEMENTED` | Requires vault endpoint modeling and safety review. |
| Scheduled cancel / dead man's switch | `ExchangeService.scheduleCancel(time:)`, Settings "交易保护" controls | `PARTIAL / NEEDS LIVE TEST` | Encodes official `scheduleCancel` with optional `time`; Settings can schedule a 60-second full cancel or clear it under `Testnet + agentReady`. Needs Testnet live validation and official web state comparison. |
| `approveAgent` | Testnet external-signature submit flow + WalletConnect request/signature path | `PARTIAL / NEEDS LIVE TEST` | Official SDK shows `approveAgent` is user-signed typed data by the main wallet. The app can submit pasted signatures, rejects expired local typed-data drafts, includes `valid_until` in agentName by default, builds the WalletConnect `eth_signTypedData_v4` payload, sends it through Reown Sign when a compatible session exists, parses the returned signature, and submits `/exchange approveAgent`. No live compatible-wallet proof yet. |

## Signing & Wallet Audit

| Requirement | Current implementation | Status | Risk / next step |
|---|---|---:|---|
| Orders/cancels must be signed before `/exchange` | `ExchangeService.send` always calls `signer.sign(...)` before request body is sent | `PASS` | Keep invariant covered by tests. |
| Agent-signed action expiry | `ExchangeService.send` computes `expiresAfter = nonce + 30_000`, signs with that value, and includes it in the envelope | `PASS / NEEDS LIVE TEST` | Matches the official SDK action-hash behavior for optional expiry. App tests cover propagation and the no-expiry compatibility path. |
| Mainnet writes should not be accidentally enabled during QA | `TradeViewModel.submit`, `updateLeverage`, and `updateIsolatedMargin` reject non-testnet | `PASS` | Covered by App unit tests. Mainnet can only be enabled after explicit future change. |
| Ticket validation before submit | `validationIssue` checks market, size, price/slippage, size `szDecimals`, perp price tick/significant-figure rules, minimum opening notional, and account-backed reduce-only position size/direction when `clearinghouseState` is available | `PARTIAL` | User-entered limit/trigger precision, generated IOC/trigger execution-price rounding, sub-`10 USDC` opening-order rejection, account context exposure, reduce-only / TP-SL position checks, l2Book-based market slippage/depth estimates, and margin-tier risk estimates are covered by App tests. Still needs live QA. |
| Exchange rejection feedback | `ExchangeUserMessage.summary(for:)`, `ExchangeStatus.error`, `HyperliquidError.exchange` | `PARTIAL / NEEDS LIVE TEST` | Common documented rejection families produce actionable Chinese UI messages and retain raw exchange text. App tests cover classification for tick size, minimum notional, post-only crossing, missing orders, nonce, and expired actions. Needs live Testnet rejection sampling. |
| Agent key storage | Keychain device-only + biometric signing confirmation | `PARTIAL` | Add optional Secure Enclave strategy later. |
| Agent address generation | `Secp256k1Signer.ethereumAddress` | `PASS` | App test covers known private key -> public key -> Ethereum address, locking down the pending-agent address derivation path. |
| Agent approval | Testnet external-signature submit + WalletConnect request/signature path | `PARTIAL / NEEDS LIVE TEST` | External-signature path includes typed-data TTL and `valid_until` agent expiry. WalletConnect request payload/config readiness and session compatibility gating are unit-tested; Reown SDK is linked; pairing/session/signature request code exists. Add real Project ID and compatible-wallet live QA. |
| Nonce generation | actor-local monotonic milliseconds | `PARTIAL` | Needs live signer/account QA and persistence strategy if future concurrent services share a signer. |
| Spot asset IDs | documented as `10000 + index` in README, not modeled in code | `NOT IMPLEMENTED` | Add distinct `SpotMarket` and order encoding. |

## UI & Interaction Audit

| Screen/control | Current behavior | Status | Required fix |
|---|---|---:|---|
| Markets list | Loads perps and streams mids | `PASS` | Add performance test for 230+ rows under live updates. Common crypto icons load from an open-source network source; unsupported assets use ticker fallback. |
| Markets category tabs | Horizontal scroll; no pull-to-refresh | `PASS` | Spot/HIP-3 labels should be disabled or backed by real data. |
| Markets search/sort/favorites | Local UI behavior works | `PASS` | Persisted favorites are local-only; acceptable. |
| Coin detail chart | Candles render and update | `PARTIAL` | Replaced hand-drawn chart with TradingView Lightweight Charts via WKWebView. Still needs offline bundling of the JS library and deeper chart QA. |
| Coin detail order book/trades tabs | Data exists in view model | `PARTIAL` | Verify tab switching exposes all data correctly on device. |
| Trade ticket | Validates and builds `OrderRequest`; submits `updateLeverage` and isolated-margin add/remove | `PARTIAL` | Size `szDecimals`, user-entered price precision, generated market/trigger execution-price rounding, minimum opening notional, real available balance display, account-backed reduce-only / TP-SL checks, l2Book-based market slippage/depth estimates, and margin/liquidation risk estimates are covered by App tests. Still needs live QA for estimates, TP/SL, leverage, and isolated-margin actions. |
| Trade live order book | REST + WS l2 book | `PASS / NEEDS LIVE TEST` | Reconnect snapshot recovery is wired; needs weak-network QA. |
| Trade account tabs / sort | Removed | `PASS` | Removed until real balances/open orders/positions are wired. |
| Portfolio overview | Read-only account summary | `PARTIAL` | Needs cross-check with official web for real active account. |
| Portfolio pull-to-refresh | `.refreshable` still present | `ACCEPTABLE / REVIEW` | User objected to market refresh; account manual refresh may be OK, but confirm UX. |
| Portfolio deposit/transfer/withdraw | Explicitly unavailable | `PASS` | No longer clickable empty actions; still needs real flows later. |
| Settings network picker | Changes environment through `@AppStorage` | `PASS` | Keep explicit warning that writes remain testnet-only. |
| Settings generated agent | Generates pending key, copies typed data, submits signed Testnet approveAgent | `PARTIAL / NEEDS LIVE TEST` | No local fake activation remains. Copied typed data expires after 10 minutes and generated agents default to a `valid_until` expiry. WalletConnect readiness, SDK link, Project ID injection, request-copy support, pairing, session state, and WC signature-submit controls exist. Needs live wallet QA. |
| Globe buttons | Removed from visible feature chrome | `PASS` | Re-add only when language switching exists. |
| Vaults sheet | Not exposed | `PASS` | Removed visible entry point to the placeholder; re-add only after real vault API and UX are wired. |

## Safety Invariant Check

Current code search confirms:

- `Hyperliquid/Core/Networking/ExchangeService.swift` is the only file constructing `environment.exchangeURL`.
- `ExchangeService.send(action:)` signs before constructing the final exchange envelope.
- Agent-signed `ExchangeService.send(action:)` actions use one `expiresAfter` value for both the
  signer and final exchange envelope; `approveAgent` bypasses the agent signer and omits
  `expiresAfter`.
- App tests cover signer failure before POST, proving unsigned `/exchange` actions are not sent when signing fails.
- `TradeViewModel.submit(...)` rejects all environments except `.testnet`.
- `TradeViewModel.updateLeverage(...)` rejects all environments except `.testnet`.
- `TradeViewModel.updateIsolatedMargin(...)` rejects all environments except `.testnet`.
- `TradeViewModel.submit(...)` rejects all wallet states except `.agentReady`.
- `TradeViewModel.submit(...)` rejects invalid tickets before building `OrderRequest`.

Conclusion: current real write risk is controlled. The highest-risk future changes are enabling mainnet writes, adding transfer/withdraw actions, or adding in-app agent approval without a correctly audited main-wallet signing path.

## Verification Checklist

Run and record these after every meaningful audit/fix batch:

```bash
swift test --package-path ThirdParty/HLsecp256k1
```

XcodeBuildMCP:

- `session_show_defaults`
- `build_run_sim` with `--initial-tab markets`
- `build_run_sim` with `--initial-tab trade`
- `build_run_sim` with `--initial-tab portfolio`
- Screenshot/describe UI for Markets, Trade, Portfolio, and Settings

Manual/live QA still required:

- Testnet order placement with a low-risk funded testnet account and approved agent.
- Testnet TP/SL trigger order placement and cancellation against official web behavior.
- Testnet `updateLeverage` on a low-risk market, then compare account/position leverage with official web.
- Testnet `scheduleCancel`: set a 60-second cancel, verify resting orders are canceled, then clear a scheduled cancel and compare with official web behavior.
- Testnet cancel after placing a resting order.
- Compare Trade opening-margin, maintenance-margin tier, and liquidation estimates against Hyperliquid Web for isolated and cross positions.
- WebSocket disconnect/reconnect under background/foreground and network interruption.
- Account state comparison against Hyperliquid web for an address with active positions, open orders, and fills.
- UI tap audit: every visible button either performs a real action, opens a real sheet, or is explicitly disabled.

## Latest Verification Results

2026-06-18:

| Check | Result | Notes |
|---|---:|---|
| `.github/workflows/ios-ci.yml` YAML parse | `PASS` | Parsed locally with Ruby `YAML.load_file`; workflow uses explicit `bash`, dynamic iPhone Simulator selection, App tests, warning/error scan, and secp package tests. |
| `xcodebuild -project Hyperliquid.xcodeproj -scheme Hyperliquid -sdk iphonesimulator26.5 -destination 'platform=iOS Simulator,name=iPhone 17' test` | `PASS` | 61 App tests, 0 failures; no `warning:`/`error:` matches in `/tmp/hyperliquid-test.log`. |
| `swift test --package-path ThirdParty/HLsecp256k1` | `PASS` | 1 XCTest, 0 failures; known Hyperliquid digest signing vector passes. |
| `xcodebuild -resolvePackageDependencies -project Hyperliquid.xcodeproj -scheme Hyperliquid` | `PASS` | Reown `reown-swift` resolved at `2.3.0`; `WalletConnect` product links with the app and test targets. |
| XcodeBuildMCP `build_run_sim --initial-tab markets` | `PASS` | Succeeded on iPhone 17 / iOS 26.5, 0 errors / 0 warnings. |
| XcodeBuildMCP `build_run_sim --initial-tab trade` | `PASS` | Succeeded on iPhone 17 / iOS 26.5, 0 errors / 0 warnings. |
| XcodeBuildMCP `build_run_sim --initial-tab portfolio` | `PASS` | Succeeded on iPhone 17 / iOS 26.5, 0 errors / 0 warnings. Screenshot: `/var/folders/ng/7c0nyqrn2695ym7vl6th7y7c0000gn/T/screenshot_optimized_6d2391b6-9798-4cd3-8cef-a2fcfd847bd0.jpg`. |

## Priority Fix List

1. Run live weak-network/reconnect QA for Markets, Trade book, CoinDetail, and Portfolio.
2. Run live Testnet QA for approveAgent, order, cancel, modify, leverage update, scheduleCancel, close, and TP/SL trigger orders.
3. Configure a real Reown Project ID and run compatible-wallet live QA for WalletConnect pairing/session signing and Testnet `approveAgent`; keep the current external-signature flow visibly labeled until then.
4. Continue removing, disabling, or wiring no-op controls. The first cleanup removed globe buttons, fake chart tools, fake account sort/tabs, empty portfolio funding buttons, and the placeholder Vaults entry point.
5. Validate weak-network reconnect behavior on device for Markets, Trade book, CoinDetail, and Portfolio.
6. Implement spot and HIP-3 only after separate models and asset ID encoding are added.

## Repo Hygiene

- All source code committed to `main` on 2026-06-19 (221 files, 52,501 insertions).
- `.gitignore` excludes `.build/`, `DerivedData/`, `xcuserdata/`, and SPM `Package.resolved`
  (except the Xcode project-shared one for WalletConnect dependency pinning).
- `ThirdParty/HLsecp256k1/.build` (203M build artifacts) is confirmed untracked.
