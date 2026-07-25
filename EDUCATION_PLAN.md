# HyperExchange 专业级模拟投资教育软件 — 完整规划

> 目标：让 HyperExchange 成为专业级模拟投资教育软件
> 文档版本：v1.0 | 基于 2026-06-22 代码审计

---

## 一、现状盘点

### 已具备基础
- ✅ 4-Tab 原生 SwiftUI 结构（市场、交易、账户、学习）
- ✅ 虚拟交易引擎（基础买卖、持仓、盈亏、历史）
- ✅ 9 课基础课程（入门、合约、风险、实战 4 轨）
- ✅ 简单测验 + 完成进度
- ✅ 虚拟余额 10,000 USDC，基础数据持久化
- ✅ 实时行情对接 Hyperliquid WebSocket/REST

### 现有不足
- ❌ 课程仅 9 课，覆盖不全面，无进阶专题
- ❌ 虚拟引擎无真实杠杆/保证金/强平模拟
- ❌ 无术语词典、引导式练习、徽章、学习分析
- ❌ 学习模块只是静态阅读，无交互式任务

---

## 二、核心目标

### 2.1 课程升级（从 9 课 → 28 课）

| 轨道 | 现有 | 新增 | 总计 |
|---|---|---|---|
| 入门基础 | 3 课 | 1 课 | 4 课 |
| 合约进阶 | 2 课 | 4 课 | 6 课 |
| 风险管控 | 3 课 | 5 课 | 8 课 |
| 实战策略 | 2 课 | 4 课 | 6 课 |
| 交易心理 | 0 课 | 4 课 | 4 课 |
| **合计** | **9 课** | **18 课** | **28 课** |

**新增专题：**
1. **资金费率**（轨道：合约进阶）— 2 课：资金费率原理、正负费率的套利与成本
2. **仓位管理**（轨道：风险管控）— 2 课：仓位计算、金字塔加仓与减仓
3. **风险收益比**（轨道：风险管控）— 2 课：R/R 概念、设定合理 R/R 的实战
4. **止损止盈**（轨道：实战策略）— 2 课：止损类型、止盈策略与移动止损
5. **交易心理**（新轨道）— 4 课：FOMO/恐惧、纪律与计划、复盘习惯、长期心态

### 2.2 虚拟引擎升级（必须模拟课程教的机制）

**核心要求：** 虚拟引擎必须真实模拟杠杆、保证金、强平机制。

| 机制 | 现有 | 目标 | 实现方式 |
|---|---|---|---|
| 杠杆 | 无（仓位 size 即名义本金） | 可选 1x-50x，按杠杆计算实际占用保证金 | 开仓时指定 leverage，计算 marginUsed = notional / leverage |
| 初始保证金 | 无（全额扣余额） | 按比例冻结，其余释放为可用余额 | 只冻结 marginUsed，currentBalance 扣除 marginUsed |
| 维持保证金 | 无 | 低于阈值触发强平 | 按官方 marginTables 层级模拟 |
| 强平 | 无（有字段但无逻辑） | 价格触及强平价自动市价平仓 | 实时检查未实现盈亏是否耗尽保证金 |
| 资金费率 | 无 | 每 8 小时按持仓收取/支付 | 模拟资金费率，从余额中扣除或增加 |
| 盈亏计算 | 简单价格差 | 考虑杠杆后的放大盈亏 | 杠杆不改变盈亏绝对值，但占用保证金变少，盈亏率放大 |
| 可用余额 | 无（只有 currentBalance） | 明确区分 总权益 / 已用保证金 / 可用余额 | 添加 usedMargin, availableBalance |

**强平公式（基于 Hyperliquid 逻辑）：**
```
maintenanceMargin = positionNotional * maintenanceMarginRate
liquidationPrice = entryPrice ± (entryMargin - maintenanceMargin) / |size| * direction
```

### 2.3 四块功能全部落地

| 功能 | 描述 | 技术实现 |
|---|---|---|
| **术语词典** | 50+ 交易术语，可搜索、收藏、关联课程 | DictionaryStore + SwiftUI 搜索 + 关联课程卡片 |
| **引导式练习任务** | 每课附带 1-3 个实操任务，在学习模块完成，驱动虚拟引擎 | GuidedTaskStore + 任务检查器 + 虚拟引擎接口 |
| **成就/徽章系统** | 学习、交易、风险三维度徽章，共 20+ 枚 | BadgeStore + 触发器 + 解锁动画 |
| **账户学习分析** | 学习时长、课程进度、交易表现、知识薄弱点分析 | AnalyticsStore + 数据聚合 + 图表视图 |

---

## 三、数据结构规划

### 3.1 学习轨道重定义（LearnTrack）

```swift
enum LearnTrack: String, CaseIterable {
    case basics       // 入门基础
    case perps        // 合约进阶
    case risk         // 风险管控
    case strategy     // 实战策略
    case psychology   // 交易心理
}
```

### 3.2 术语词典（DictionaryTerm）

```swift
struct DictionaryTerm: Identifiable, Codable, Hashable {
    let id: String
    let term: String           // 术语（如"资金费率"）
    let definition: String     // 定义
    let explanation: String    // 通俗解释
    let example: String?         // 示例
    let relatedLessonIDs: [String]  // 关联课程
    let category: TermCategory      // 分类
    let difficulty: TermDifficulty  // 难度
}

enum TermCategory: String, CaseIterable {
    case general, order, margin, leverage, liquidation, risk, psychology, strategy
}
```

### 3.3 引导式任务（GuidedTask）

```swift
struct GuidedTask: Identifiable, Codable, Hashable {
    let id: String
    let lessonID: String       // 关联课程
    let title: String
    let description: String
    let taskType: TaskType     // 任务类型
    let requirements: [TaskRequirement]  // 完成条件
    let hint: String?          // 提示
    let rewardXP: Int          // 经验奖励
}

enum TaskType: String, Codable {
    case virtualTrade           // 完成一笔虚拟交易
    case setStopLoss            // 设置止损单
    case analyzeRiskReward      // 分析风险收益比
    case calculatePosition      // 计算仓位大小
    case readTerm               // 阅读术语
    case quizPerfect            // 测验满分
    case avoidLiquidation       // 在模拟中避免被强平
    case maintainPosition       // 持仓超过指定时间
}
```

### 3.4 徽章/成就（Badge）

```swift
struct Badge: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let description: String
    let category: BadgeCategory
    let tier: BadgeTier         // 铜/银/金/钻石
    let unlockCondition: UnlockCondition
    let systemImage: String
    let colorHex: String
}

enum BadgeCategory: String, CaseIterable {
    case learning, trading, risk, mastery, special
}

enum UnlockCondition: Codable {
    case lessonsCompleted(count: Int)
    case tradesCompleted(count: Int)
    case winRatePercent(Double)
    case avoidLiquidationStreak(Int)
    case riskRewardRatioMet(Double)
    case quizAverageScore(Int)
    case allLessonsInTrack(LearnTrack)
    case special(String)       // 特殊条件如"首次强平"
}
```

### 3.5 学习分析（LearningAnalytics）

```swift
struct LearningAnalytics: Codable {
    // 学习维度
    var totalStudyMinutes: Double
    var lessonOpenCounts: [String: Int]
    var quizResults: [String: QuizResult]
    
    // 交易维度
    var virtualTradeStats: VirtualTradeStats
    var riskProfile: RiskProfile
    
    // 知识薄弱点
    var weakTopics: [String]    // 基于测验错误
    var strongTopics: [String]
}

struct VirtualTradeStats: Codable {
    var totalTrades: Int
    var longWinRate: Double
    var shortWinRate: Double
    var avgRiskReward: Double
    var avgLeverageUsed: Double
    var liquidationCount: Int
    var maxDrawdownPercent: Double
}
```

---

## 四、虚拟引擎升级方案

### 4.1 模型增强

```swift
struct VirtualPortfolio {
    // 余额体系
    var totalEquity: Double           // 总权益 = 余额 + 未实现盈亏
    var availableBalance: Double      // 可用余额（可开新仓）
    var usedMargin: Double            // 已用保证金（所有仓位冻结）
    var startingBalance: Double
    
    // 统计（已有）
    var totalPnL, winCount, lossCount...
    
    // 新增
    var totalFundingPaid: Double      // 累计支付资金费率
    var totalFundingReceived: Double  // 累计收到资金费率
    var maxLeverageUsed: Double
}

struct VirtualPosition {
    // 已有
    let coin, assetID, size, entryPrice, timestamp
    
    // 新增
    var leverage: Double              // 实际杠杆倍数
    var marginMode: MarginMode      // cross / isolated
    var liquidationPrice: Double?   // 计算出的强平价
    var marginUsed: Double            // 该仓位占用保证金
    var unrealizedPnL: Double?      // 最新未实现盈亏
    var fundingCostAccrued: Double  // 累计资金费率成本
}
```

### 4.2 强平检查（每 tick 或价格更新时）

```swift
func checkLiquidations(currentPrices: [String: Double]) {
    for position in positions {
        guard let price = currentPrices[position.coin],
              let liqPrice = position.liquidationPrice else { continue }
        
        let isLiquidated = position.isLong 
            ? price <= liqPrice 
            : price >= liqPrice
        
        if isLiquidated {
            executeLiquidation(position, atPrice: price)
        }
    }
}
```

### 4.3 资金费率模拟

```swift
struct FundingRateSnapshot {
    let coin: String
    let rate: Double          // 如 0.0001 = 0.01%
    let timestamp: Date
}

// 每 8 小时（或模拟时间加速）对持仓应用资金费率
func applyFundingRates(rates: [String: Double]) {
    for position in positions {
        guard let rate = rates[position.coin] else { continue }
        let notional = abs(position.size) * currentPrice
        let funding = notional * rate
        position.fundingCostAccrued += funding
        portfolio.totalEquity -= funding  // 从总权益扣除
        // 若 funding < 0（收到资金），则增加
    }
}
```

---

## 五、UI 架构规划

### 5.1 学习 Tab 结构重设计

```
LearnView (Tab)
├── LearnHomeView
│   ├── ProgressHeader（学习进度总览）
│   ├── TrackPicker（5 轨道切换）
│   ├── ContinueLearningCard
│   ├── LessonList（当前轨道课程列表）
│   └── QuickAccessGrid（术语词典、任务、徽章、分析入口）
├── LearnLessonDetailView
│   ├── LessonContent（sections）
│   ├── InteractiveDemo（交互式演示，如杠杆滑块）
│   ├── QuizCard
│   ├── GuidedTaskCard（引导式任务）
│   └── RelatedAction（去练习）
├── DictionaryView（术语词典）
│   ├── SearchBar
│   ├── CategoryFilter
│   └── TermList / TermDetail
├── TasksView（引导式任务）
│   ├── ActiveTasks
│   ├── CompletedTasks
│   └── TaskDetail + 虚拟引擎联动
├── BadgesView（徽章）
│   ├── BadgeGrid（按分类）
│   ├── Locked / Unlocked 状态
│   └── UnlockAnimation
└── AnalyticsView（学习分析）
    ├── StudyTimeChart
    ├── ProgressRadar
    ├── TradePerformance
    └── WeakTopicsCard
```

### 5.2 虚拟交易与学习的联动

```
任务触发 → 导航到 Trade Tab → 虚拟引擎执行 → 回调任务检查器
                ↑                                    ↓
          用户操作（买卖/设止损）            任务完成 → 更新 Badge + XP
```

---

## 六、实施阶段

### Phase 1: 数据层与模型（Day 1-2）
- [ ] 重构 LearnModels（5 轨道 + 新字段）
- [ ] 创建 DictionaryModels + DictionaryStore
- [ ] 创建 GuidedTaskModels + GuidedTaskStore
- [ ] 创建 BadgeModels + BadgeStore
- [ ] 创建 AnalyticsModels + AnalyticsStore
- [ ] 升级 VirtualTradingModels（保证金/杠杆/强平/资金费率）

### Phase 2: 内容层（Day 2-3）
- [ ] 重写 LearnCurriculum（28 课完整内容）
- [ ] 创建 DictionaryContent（50+ 术语）
- [ ] 创建 GuidedTaskContent（每课关联任务）
- [ ] 创建 BadgeContent（20+ 徽章定义）

### Phase 3: 虚拟引擎升级（Day 3-4）
- [ ] 重写 VirtualTradingEngine（保证金/杠杆/强平）
- [ ] 添加资金费率模拟
- [ ] 添加强平动画与通知
- [ ] 添加可用余额计算

### Phase 4: UI 层（Day 4-6）
- [ ] 重构 LearnView（5 轨道 + 快捷入口）
- [ ] 创建 DictionaryView
- [ ] 创建 TasksView（任务中心）
- [ ] 创建 BadgesView
- [ ] 创建 AnalyticsView
- [ ] 更新 LearnLessonDetailView（添加任务卡片、交互演示）

### Phase 5: 集成与测试（Day 6-7）
- [ ] 任务与虚拟引擎联动
- [ ] 徽章触发器集成
- [ ] 分析数据聚合
- [ ] 数据迁移（旧进度兼容）
- [ ] 单元测试

---

## 七、验收标准

1. **课程**：28 课全部可读，含测验，5 轨道完整
2. **虚拟引擎**：支持 1x-50x 杠杆，有真实保证金计算，强平自动触发，资金费率模拟
3. **术语词典**：50+ 术语，可搜索，有分类，关联课程
4. **引导任务**：每课至少 1 个任务，可驱动虚拟引擎完成
5. **徽章**：20+ 枚，有解锁动画，按学习/交易/风险分类
6. **学习分析**：有图表展示学习时长、进度、交易表现、薄弱点
7. **构建**：零编译错误，零 warning，测试通过
8. **数据迁移**：老用户进度不丢失

---

## 八、文件清单

### 新增/修改文件

| 文件 | 类型 | 说明 |
|---|---|---|
| `LearnModels.swift` | 修改 | 扩展轨道、新增任务/徽章/分析字段 |
| `LearnCurriculum.swift` | 重写 | 28 课内容 |
| `DictionaryModels.swift` | 新增 | 术语数据模型 |
| `DictionaryContent.swift` | 新增 | 50+ 术语内容 |
| `DictionaryStore.swift` | 新增 | 术语存储/搜索 |
| `DictionaryView.swift` | 新增 | 术语词典 UI |
| `GuidedTaskModels.swift` | 新增 | 任务数据模型 |
| `GuidedTaskContent.swift` | 新增 | 任务内容定义 |
| `GuidedTaskStore.swift` | 新增 | 任务状态管理 |
| `TasksView.swift` | 新增 | 任务中心 UI |
| `BadgeModels.swift` | 新增 | 徽章数据模型 |
| `BadgeContent.swift` | 新增 | 徽章内容定义 |
| `BadgeStore.swift` | 新增 | 徽章状态管理 |
| `BadgesView.swift` | 新增 | 徽章墙 UI |
| `AnalyticsModels.swift` | 新增 | 分析数据模型 |
| `AnalyticsStore.swift` | 新增 | 分析数据聚合 |
| `AnalyticsView.swift` | 新增 | 学习分析 UI |
| `VirtualTradingModels.swift` | 修改 | 扩展保证金/杠杆/强平/资金费率 |
| `VirtualTradingEngine.swift` | 重写 | 真实保证金与强平引擎 |
| `LearnView.swift` | 修改 | 5 轨道 + 快捷入口 |
| `LearnLessonDetailView.swift` | 修改 | 添加任务卡片、交互演示 |
| `RootView.swift` | 不修改 | 保持 4 Tab，学习 Tab 内嵌所有新模块 |

---

## 九、附录：课程详细大纲

### 轨道 1: 入门基础（4 课）

1. **市场在交易什么？**（已有）— 交易对、现货 vs 合约
2. **现货交易是什么？**（已有）— 买入持有、现货余额
3. **传统金融标签是什么？**（已有）— 官方元数据、规则
4. **订单簿与撮合机制**（新增）— Bid/Ask、深度、撮合原理

### 轨道 2: 合约进阶（6 课）

5. **什么是永续合约？**（已有）— 无到期日、资金费率
6. **做多与做空**（已有）— 方向、开仓平仓
7. **资金费率（上）**（新增）— 原理：为什么有资金费率、正负费率含义、8 小时周期
8. **资金费率（下）**（新增）— 成本计算、对持仓的影响、费率套利概念
9. **标记价格与指数价格**（新增）— 为什么用标记价格、指数价格来源
10. **永续合约与交割合约对比**（新增）— 差异、何时用哪种

### 轨道 3: 风险管控（8 课）

11. **什么是保证金？**（已有）— 初始/维持保证金
12. **杠杆是什么？**（已有）— 放大效应
13. **什么是强平？**（已有）— 强平机制
14. **仓位管理（上）**（新增）— 头寸大小计算、凯利公式入门、2% 规则
15. **仓位管理（下）**（新增）— 金字塔加仓、减仓策略、固定分数法
16. **风险收益比（上）**（新增）— R/R 概念、1:2 规则、期望值
17. **风险收益比（下）**（新增）— 设定合理 R/R、结合胜率、实战例子
18. **保证金模式：全仓 vs 逐仓**（新增）— 区别、风险、选择策略

### 轨道 4: 实战策略（6 课）

19. **限价单与市价单**（已有）— 订单类型
20. **如何读懂盈亏？**（已有）— PnL 计算
21. **止损（上）**（新增）— 止损类型：固定止损、跟踪止损、技术位止损
22. **止损（下）**（新增）— 止损心理、常见错误、止损与仓位管理结合
23. **止盈策略**（新增）— 目标止盈、分批止盈、移动止盈、R/R 止盈
24. **组合策略：一个完整交易计划**（新增）— 入场条件、止损、止盈、仓位、复盘

### 轨道 5: 交易心理（4 课）

25. **FOMO 与恐惧**（新增）— 识别 FOMO、追涨杀跌陷阱、如何控制恐惧
26. **交易纪律与计划**（新增）— 为什么需要计划、计划模板、执行纪律
27. **复盘习惯**（新增）— 交易日志、数据复盘、从错误中学习
28. **长期心态与持续学习**（新增）— 市场永远有机会、持续学习、风险管理是生存

---

*本文档为 HyperExchange 教育版转型规划。实施后 app 将从基础交易学习工具升级为专业级模拟投资教育平台。*
