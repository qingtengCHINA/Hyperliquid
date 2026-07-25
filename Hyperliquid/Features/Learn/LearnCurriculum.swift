//
//  LearnCurriculum.swift
//  HyperExchange
//
//  28 课完整课程大纲：入门基础(4) + 合约进阶(6) + 风险管控(8) + 实战策略(6) + 交易心理(4)
//

import Foundation

enum LearnCurriculum {
    static let lessons: [LearnLesson] = [
        // 市场在交易什么？
        LearnLesson(
            id: "basics-market",
            track: .basics,
            title: "市场在交易什么？",
            durationMinutes: 3,
            summary: "认识交易对、现货与合约，以及本 App 的虚拟资金。",
            sections: [
                LearnSection(id: "b1", heading: "交易对是什么", body: "BTC-USDC 表示用 USDC 计价买卖 BTC。价格来自 Hyperliquid 公开行情。", callout: "在「市场」页先观察 K 线与成交。", analogy: "像看赛事实时比分。", interactive: nil),
                LearnSection(id: "b2", heading: "现货 vs 合约", body: "现货更像持有资产；永续合约可做多也可做空，常带杠杆。", callout: "本 App 虚拟下单不涉及真实钱包。", analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "bq1", question: "HyperExchange 里的资金是？", options: ["真实 USDC", "虚拟练习金", "银行转账", "股票账户"], correctIndex: 1, explanation: "行情真实，资金虚拟。")
            ],
            relatedTab: .markets,
            taskIDs: ["task-basics-market-1"],
            termIDs: ["term-trading-pair", "term-spot", "term-perp"],
            difficulty: .beginner
        ),

        // 现货交易是什么？
        LearnLesson(
            id: "basics-spot",
            track: .basics,
            title: "现货交易是什么？",
            durationMinutes: 4,
            summary: "认识买入持有、现货余额和与合约的区别。",
            sections: [
                LearnSection(id: "b3", heading: "现货更像直接持有", body: "现货买入后，你持有的是资产本身，而不是一张方向合约。", callout: "在「市场」页切到现货分类观察价格。", analogy: "像买下一本书，而不是押它会涨价。", interactive: nil),
                LearnSection(id: "b4", heading: "为什么现货波动更直观", body: "现货盈亏通常只跟价格涨跌有关，没有杠杆和强平的复杂规则。", callout: "初学者建议先从现货概念开始。", analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "bq2", question: "现货交易更接近哪种理解？", options: ["押方向合约", "直接持有资产", "只看手续费", "必须每天平仓"], correctIndex: 1, explanation: "现货更像直接持有资产。")
            ],
            relatedTab: .markets,
            taskIDs: ["task-basics-spot-1"],
            termIDs: ["term-spot"],
            difficulty: .beginner
        ),

        // 传统金融标签是什么？
        LearnLesson(
            id: "basics-tradfi",
            track: .basics,
            title: "传统金融标签是什么？",
            durationMinutes: 4,
            summary: "理解股票、指数、外汇等传统资产在 Hyperliquid 里的展示方式。",
            sections: [
                LearnSection(id: "b5", heading: "传统金融不是随便贴标签", body: "市场页里的传统金融分类，来自 Hyperliquid 官方元数据，不是 App 自己编的名单。", callout: "如果某个标的没数据，说明官方当前没有对应行情。", analogy: "像看交易所公告里的可交易名单。", interactive: nil),
                LearnSection(id: "b6", heading: "学习时先看规则", body: "不同传统资产可能有不同交易时段、最小变动单位和风险特征。初学先观察，不急着下单。", callout: "本 App 只做虚拟练习，重点是理解概念。", analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "bq3", question: "传统金融列表应该来自哪里？", options: ["用户自己添加", "App 随机生成", "Hyperliquid 官方数据", "社交媒体"], correctIndex: 2, explanation: "名单应跟官方元数据同步。")
            ],
            relatedTab: .markets,
            taskIDs: [],
            termIDs: [],
            difficulty: .beginner
        ),

        // 订单簿与撮合机制
        LearnLesson(
            id: "basics-orderbook",
            track: .basics,
            title: "订单簿与撮合机制",
            durationMinutes: 5,
            summary: "认识订单簿、Bid/Ask、撮合原理，理解市场深度。",
            sections: [
                LearnSection(id: "b7", heading: "订单簿是什么", body: "订单簿是按价格排序的买单(Bid)和卖单(Ask)列表。买单在下方（低价），卖单在上方（高价）。", callout: "在「币种详情」页切换到订单簿观察。", analogy: "像拍卖会的报价板，买方喊价由低往高，卖方要价由高往低。", interactive: nil),
                LearnSection(id: "b8", heading: "撮合机制", body: "当买方出价 ≥ 卖方要价时，交易撮合成功。价格优先、时间优先。", callout: "市价单立即与最优报价撮合；限价单等待价格到达。", analogy: "买方喊 100 元，卖方要 99 元，双方一拍即合，以 99.5 成交。", interactive: nil),
                LearnSection(id: "b9", heading: "深度与流动性", body: "深度表示每个价格附近有多少挂单。深度越大，大额订单对价格影响越小。", callout: "深度薄的市场容易出现大滑点。", analogy: "浅水区跳下去水花大；深水区跳下去平静。", interactive: InteractiveDemo(demoType: "orderBookDepth", title: "订单簿深度演示", description: "拖动滑块观察不同价格附近的挂单深度变化。"))
            ],
            quiz: [
                LearnQuizItem(id: "bq4", question: "订单簿中，卖单(Ask)通常在？", options: ["价格较低的位置", "价格较高的位置", "随机分布", "只在最底部"], correctIndex: 1, explanation: "卖单(Ask)在上方，价格更高。"),
                LearnQuizItem(id: "bq5", question: "市价单会？", options: ["等待价格到达", "立即与最优价撮合", "永远不成交", "只挂不买"], correctIndex: 1, explanation: "市价单立即吃掉最优报价。")
            ],
            relatedTab: .markets,
            taskIDs: ["task-basics-orderbook-1"],
            termIDs: ["term-orderbook", "term-ask-bid", "term-spread"],
            difficulty: .beginner
        ),

        // 什么是永续合约？
        LearnLesson(
            id: "perps-intro",
            track: .perps,
            title: "什么是永续合约？",
            durationMinutes: 4,
            summary: "没有到期日，通过资金费率贴近现货。",
            sections: [
                LearnSection(id: "p1", heading: "永续 = 无交割日", body: "永续合约可长期持仓，资金费率让价格不偏离现货过远。", callout: "初学先关注价格与仓位。", analogy: nil, interactive: nil),
                LearnSection(id: "p2", heading: "持仓量", body: "持仓量是未平仓合约规模，不等于谁拥有多少币。", callout: nil, analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "pq1", question: "永续合约最大特点是？", options: ["每天必须平仓", "没有固定到期日", "只能做多", "不能用杠杆"], correctIndex: 1, explanation: "永续无固定交割日。")
            ],
            relatedTab: .markets,
            taskIDs: ["task-perps-intro-1"],
            termIDs: ["term-perp", "term-open-interest"],
            difficulty: .beginner
        ),

        // 做多与做空
        LearnLesson(
            id: "perps-long-short",
            track: .perps,
            title: "做多与做空",
            durationMinutes: 5,
            summary: "做多赌涨；做空赌跌。方向错了会亏损。",
            sections: [
                LearnSection(id: "p3", heading: "做多（Long）", body: "认为价格会涨：买入开仓，更高价平仓。在交易页选「买入 / 做多」。", callout: "练习用小仓位。", analogy: "低价囤货、高价卖出。", interactive: nil),
                LearnSection(id: "p4", heading: "做空（Short）", body: "认为价格会跌：卖出开仓，更低价平仓。在交易页选「卖出 / 做空」。", callout: "做空是看跌观点。", analogy: "先高价卖、后低价买回。", interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "pq2", question: "你认为 BTC 会下跌，应？", options: ["做多", "做空", "只看不交易", "充值真钱"], correctIndex: 1, explanation: "看跌用做空。")
            ],
            relatedTab: .trade,
            taskIDs: ["task-perps-longshort-1", "task-perps-longshort-2"],
            termIDs: ["term-direction", "term-open-close"],
            difficulty: .beginner
        ),

        // 资金费率（上）
        LearnLesson(
            id: "perps-funding",
            track: .perps,
            title: "资金费率（上）",
            durationMinutes: 5,
            summary: "资金费率的原理：为什么有资金费率、正负费率含义、8 小时周期。",
            sections: [
                LearnSection(id: "p5", heading: "为什么有资金费率", body: "永续合约没有到期日，资金费率是多空双方之间的定期支付，用来让合约价格锚定现货。", callout: "资金费率不是手续费，而是多空之间的资金交换。", analogy: "像租房子的房租：定期支付，让房子（合约）的价格不会偏离市场价（现货）太多。", interactive: nil),
                LearnSection(id: "p6", heading: "正负资金费率", body: "正费率表示多头付给空头（合约价高于现货）；负费率表示空头付给多头（合约价低于现货）。", callout: "高正费率意味着多头过热，可能回调。", analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "pq3", question: "资金费率为正时，谁付钱？", options: ["空头付给多头", "多头付给空头", "平台收取", "没人付钱"], correctIndex: 1, explanation: "正费率 = 多头付给空头。"),
                LearnQuizItem(id: "pq4", question: "资金费率通常多久结算一次？", options: ["1 小时", "8 小时", "24 小时", "1 周"], correctIndex: 1, explanation: "通常每 8 小时结算一次。")
            ],
            relatedTab: .markets,
            taskIDs: ["task-perps-funding-1"],
            termIDs: ["term-funding-rate", "term-funding-interval", "term-positive-funding", "term-negative-funding"],
            difficulty: .beginner
        ),

        // 资金费率（下）
        LearnLesson(
            id: "perps-funding-2",
            track: .perps,
            title: "资金费率（下）",
            durationMinutes: 5,
            summary: "资金费率成本计算、对持仓的影响、费率套利概念。",
            sections: [
                LearnSection(id: "p7", heading: "资金成本计算", body: "资金成本 = 名义价值 × 资金费率 × 结算次数。长期持仓必须考虑这笔成本。", callout: "假设资金费率 0.01%，你持有 10,000 名义价值多单，每 8 小时支付 1 USDC，一天 3 USDC。", analogy: "像信用卡利息：每天看起来不多，日积月累可能吃掉你的利润。", interactive: nil),
                LearnSection(id: "p8", heading: "费率套利概念", body: "当资金费率持续为正，做空可以赚取资金费。当费率持续为负，做多可以赚取资金费。", callout: "套利需要对冲现货风险，初学者不建议尝试。", analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "pq5", question: "你持有 50,000 名义价值多单，资金费率 0.03%，一天支付多少？", options: ["15 USDC", "45 USDC", "150 USDC", "1.5 USDC"], correctIndex: 1, explanation: "50,000 × 0.03% × 3 = 45 USDC。")
            ],
            relatedTab: .portfolio,
            taskIDs: ["task-perps-funding-2"],
            termIDs: ["term-funding-cost"],
            difficulty: .beginner
        ),

        // 标记价格与指数价格
        LearnLesson(
            id: "perps-mark-price",
            track: .perps,
            title: "标记价格与指数价格",
            durationMinutes: 4,
            summary: "为什么用标记价格、指数价格来源、对盈亏和强平的影响。",
            sections: [
                LearnSection(id: "p9", heading: "标记价格 (Mark Price)", body: "用于计算未实现盈亏和强平价的参考价格，基于指数价格加一小部分资金费率调整。", callout: "标记价格防止单一交易所价格被操纵导致错误强平。", analogy: "像考试评分去掉最高最低分取平均，防止异常值影响。", interactive: nil),
                LearnSection(id: "p10", heading: "指数价格 (Index Price)", body: "从多个现货交易所价格加权平均得出，更难以被操纵。", callout: "Hyperliquid 的指数价格来自多个头部交易所。", analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "pq6", question: "标记价格的主要作用是？", options: ["更好看", "防止操纵导致错误强平", "计算手续费", "决定资金费率"], correctIndex: 1, explanation: "标记价格基于多交易所平均，更稳定。")
            ],
            relatedTab: .markets,
            taskIDs: ["task-perps-markprice-1"],
            termIDs: ["term-mark-price", "term-index-price"],
            difficulty: .beginner
        ),

        // 永续与交割合约对比
        LearnLesson(
            id: "perps-vs-delivery",
            track: .perps,
            title: "永续与交割合约对比",
            durationMinutes: 4,
            summary: "永续合约与交割期货的差异、何时用哪种。",
            sections: [
                LearnSection(id: "p11", heading: "交割合约有到期日", body: "交割期货在特定日期到期交割，到期前必须平仓或实物交割。", callout: "交割合约通常没有资金费率，但移仓有成本。", analogy: nil, interactive: nil),
                LearnSection(id: "p12", heading: "永续 vs 交割怎么选", body: "短线交易和频繁操作更适合永续合约；长期对冲可能适合交割合约。", callout: "初学者建议先用永续合约练习。", analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "pq7", question: "交割合约与永续合约的主要区别是？", options: ["交割合约有到期日", "永续合约手续费更高", "交割合约只能做多", "没有区别"], correctIndex: 0, explanation: "交割合约有固定到期日。")
            ],
            relatedTab: .markets,
            taskIDs: ["task-perps-vs-delivery"],
            termIDs: ["term-perp"],
            difficulty: .beginner
        ),

        // 什么是保证金？
        LearnLesson(
            id: "risk-margin",
            track: .risk,
            title: "什么是保证金？",
            durationMinutes: 4,
            summary: "保证金是风险缓冲，不是额外手续费。",
            sections: [
                LearnSection(id: "r1", heading: "初始保证金", body: "开仓时按仓位冻结一部分虚拟余额。", callout: "看交易页「虚拟余额」与「订单价值」。", analogy: "像血量上限。", interactive: nil),
                LearnSection(id: "r2", heading: "维持保证金", body: "行情不利时未实现亏损会吃掉保证金；不足时可能强平。", callout: nil, analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "rq1", question: "保证金主要用于？", options: ["平台小费", "覆盖持仓风险", "买现货", "解锁 K 线"], correctIndex: 1, explanation: "保证金用于风险缓冲。")
            ],
            relatedTab: .trade,
            taskIDs: ["task-risk-margin-1"],
            termIDs: ["term-margin", "term-initial-margin", "term-maintenance-margin"],
            difficulty: .beginner
        ),

        // 杠杆是什么？
        LearnLesson(
            id: "risk-leverage",
            track: .risk,
            title: "杠杆是什么？",
            durationMinutes: 5,
            summary: "杠杆放大收益也放大亏损。",
            sections: [
                LearnSection(id: "r3", heading: "杠杆倍数", body: "50x、20x 表示允许的最高杠杆档位。倍数越高，同样波动对账户冲击越大。", callout: "初学者建议小仓位练方向。", analogy: "放大镜更清也更容易灼伤。", interactive: nil),
                LearnSection(id: "r4", heading: "杠杆不创造利润", body: "盈亏仍由价格变动 × 仓位规模决定。", callout: "在账户页复盘胜率。", analogy: nil, interactive: InteractiveDemo(demoType: "leverageSlider", title: "杠杆模拟器", description: "拖动杠杆滑块，观察保证金、盈亏和强平风险的变化。"))
            ],
            quiz: [
                LearnQuizItem(id: "rq2", question: "提高杠杆通常会？", options: ["降低波动风险", "放大盈亏波动", "保证盈利", "取消手续费"], correctIndex: 1, explanation: "杠杆放大波动影响。")
            ],
            relatedTab: .portfolio,
            taskIDs: ["task-risk-leverage-1"],
            termIDs: ["term-leverage", "term-leverage-ratio", "term-max-leverage", "term-effective-leverage"],
            difficulty: .beginner
        ),

        // 什么是强平？
        LearnLesson(
            id: "risk-liquidation",
            track: .risk,
            title: "什么是强平？",
            durationMinutes: 4,
            summary: "保证金不足时强制平仓。",
            sections: [
                LearnSection(id: "r5", heading: "为什么会强平", body: "价格大幅不利时，未实现亏损增加；低于维持要求时会被市价平仓。", callout: "虚拟练习也要避免 All-in。", analogy: "收卷防止继续亏损扩大。", interactive: nil),
                LearnSection(id: "r6", heading: "如何降低风险", body: "减小仓位、降低杠杆、不要用光虚拟余额。", callout: "完成后用最小数量试一单。", analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "rq3", question: "强平的主要目的是？", options: ["收更多手续费", "限制亏损扩大", "帮用户盈利", "暂停行情"], correctIndex: 1, explanation: "强平是风控机制。")
            ],
            relatedTab: .trade,
            taskIDs: ["task-risk-liquidation-1", "task-risk-liquidation-2"],
            termIDs: ["term-liquidation", "term-liquidation-price", "term-insurance-fund"],
            difficulty: .beginner
        ),

        // 仓位管理（上）
        LearnLesson(
            id: "risk-position",
            track: .risk,
            title: "仓位管理（上）",
            durationMinutes: 5,
            summary: "头寸大小计算、凯利公式入门、2% 规则。",
            sections: [
                LearnSection(id: "r7", heading: "2% 规则", body: "单笔交易最大亏损不超过账户总资金的 2%。这是仓位管理的黄金法则。", callout: "连续亏 10 次也只损失约 18%。", analogy: "像打篮球每次只赌 2% 的零花钱，输光了也不伤筋动骨。", interactive: nil),
                LearnSection(id: "r8", heading: "凯利公式入门", body: "f = (bp - q) / b，其中 b 是赔率，p 是胜率。实战中通常用半凯利或四分之一凯利。", callout: "凯利公式给出理论最优仓位，但真实市场充满不确定性。", analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "rq4", question: "账户 10,000，按 2% 规则单笔最大亏损是？", options: ["200", "500", "1000", "2000"], correctIndex: 0, explanation: "10,000 × 2% = 200。"),
                LearnQuizItem(id: "rq5", question: "胜率 60%，赔率 2:1，凯利比例约？", options: ["0.1", "0.2", "0.4", "0.6"], correctIndex: 2, explanation: "(0.6×2 - 0.4)/2 = 0.4。")
            ],
            relatedTab: .trade,
            taskIDs: ["task-risk-position-1"],
            termIDs: ["term-position-sizing", "term-2-percent-rule", "term-kelly"],
            difficulty: .beginner
        ),

        // 仓位管理（下）
        LearnLesson(
            id: "risk-position-2",
            track: .risk,
            title: "仓位管理（下）",
            durationMinutes: 5,
            summary: "金字塔加仓、减仓策略、固定分数法。",
            sections: [
                LearnSection(id: "r9", heading: "金字塔加仓", body: "在盈利仓位上逐步增加仓位，但加仓量递减。错了不加，对了才加。", callout: "第一次 1 BTC，第二次 0.5 BTC，第三次 0.25 BTC。", analogy: "像金字塔，越往上越小，确保底部的仓位最重。", interactive: nil),
                LearnSection(id: "r10", heading: "固定分数法", body: "每次交易只冒固定比例的风险，如 1% 或 2%。仓位大小根据止损距离动态调整。", callout: "止损越远，仓位越小；止损越近，仓位可以越大。", analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "rq6", question: "金字塔加仓的核心原则是？", options: ["越亏越加", "盈利时加仓且递减", "每次都加相同数量", "只加不减"], correctIndex: 1, explanation: "金字塔只在盈利时加仓，且量递减。")
            ],
            relatedTab: .trade,
            taskIDs: ["task-risk-position-2"],
            termIDs: ["term-pyramiding"],
            difficulty: .beginner
        ),

        // 风险收益比（上）
        LearnLesson(
            id: "risk-riskreward",
            track: .risk,
            title: "风险收益比（上）",
            durationMinutes: 5,
            summary: "R/R 概念、1:2 规则、期望值。",
            sections: [
                LearnSection(id: "r11", heading: "风险收益比 (R/R)", body: "R/R = 风险 : 收益。好的交易者只参与 R/R 至少 1:2 的机会。", callout: "冒 1 单位风险，博取 2 单位收益。", analogy: "像掷硬币：正面赢 2 元，反面输 1 元。长期玩肯定赚钱。", interactive: InteractiveDemo(demoType: "riskRewardCalculator", title: "风险收益计算器", description: "输入入场价、止损价和止盈价，实时计算风险收益比。")),
                LearnSection(id: "r12", heading: "期望值", body: "期望值 = (胜率 × 平均盈利) - (败率 × 平均亏损)。正值意味着长期盈利。", callout: "即使胜率只有 40%，只要 R/R 足够高，期望值仍为正。", analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "rq7", question: "止损 64,000，止盈 70,000，入场 65,000，R/R 是？", options: ["1:5", "1:3", "1:2", "1:1"], correctIndex: 0, explanation: "风险 1,000，收益 5,000，R/R = 1:5。"),
                LearnQuizItem(id: "rq8", question: "胜率 40%，平均盈利 500，平均亏损 200，期望值是？", options: ["+80", "+120", "-40", "0"], correctIndex: 0, explanation: "0.4×500 - 0.6×200 = 200 - 120 = +80。")
            ],
            relatedTab: .trade,
            taskIDs: ["task-risk-riskreward-1", "task-risk-riskreward-2"],
            termIDs: ["term-risk-reward", "term-expectancy", "term-ror"],
            difficulty: .beginner
        ),

        // 风险收益比（下）
        LearnLesson(
            id: "risk-riskreward-2",
            track: .risk,
            title: "风险收益比（下）",
            durationMinutes: 5,
            summary: "设定合理 R/R、结合胜率、实战例子。",
            sections: [
                LearnSection(id: "r13", heading: "结合胜率设定 R/R", body: "胜率低时，需要更高的 R/R 补偿。胜率高时，R/R 可以稍低。", callout: "胜率 30% 的交易者，R/R 至少需要 1:3 才能长期盈利。", analogy: nil, interactive: nil),
                LearnSection(id: "r14", heading: "实战例子", body: "你分析 BTC 支撑位 64,000，阻力位 68,000。入场 65,000，止损 63,800，止盈 68,000。R/R = 1:2.7。", callout: "这是一个期望值可能为正的交易机会。", analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "rq9", question: "胜率 30%，要使期望值为正，R/R 至少需要？", options: ["1:1", "1:2", "1:3", "1:4"], correctIndex: 2, explanation: "0.3×3 - 0.7×1 = 0.2 > 0。需要 1:3。")
            ],
            relatedTab: .trade,
            taskIDs: [],
            termIDs: ["term-risk-reward"],
            difficulty: .beginner
        ),

        // 保证金模式：全仓 vs 逐仓
        LearnLesson(
            id: "risk-margin-mode",
            track: .risk,
            title: "保证金模式：全仓 vs 逐仓",
            durationMinutes: 5,
            summary: "全仓与逐仓的区别、风险对比、选择策略。",
            sections: [
                LearnSection(id: "r15", heading: "逐仓保证金 (Isolated)", body: "将特定仓位的保证金与该仓位绑定，亏损只影响该仓位。一个仓位被强平不影响其他仓位。", callout: "逐仓适合多品种同时交易，希望隔离风险的场景。", analogy: "像每个仓位有独立钱包，互不影响。", interactive: nil),
                LearnSection(id: "r16", heading: "全仓保证金 (Cross)", body: "账户中所有保证金共享给所有仓位，风险共担。一个仓位的盈利可以弥补另一个仓位的亏损。", callout: "全仓适合单品种重仓、希望更抗波动的场景。但一个仓位巨亏可能拖垮全部。", analogy: "像全家共用一张信用卡，额度共享，但一个人刷爆全家受影响。", interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "rq10", question: "逐仓模式的主要优势是？", options: ["保证金共享", "强平风险隔离", "更高的杠杆", "更低的手续费"], correctIndex: 1, explanation: "逐仓模式下，一个仓位被强平不影响其他。")
            ],
            relatedTab: .trade,
            taskIDs: ["task-risk-marginmode-1"],
            termIDs: ["term-isolated-margin", "term-cross-margin"],
            difficulty: .beginner
        ),

        // 限价单与市价单
        LearnLesson(
            id: "strategy-orders",
            track: .strategy,
            title: "限价单与市价单",
            durationMinutes: 4,
            summary: "市价单追求速度；限价单追求价格。",
            sections: [
                LearnSection(id: "sr1", heading: "市价单", body: "按当前可成交价格立即成交。滑点表示可接受的价格偏离。", callout: "虚拟市价单按标记价模拟成交。", analogy: "超市结账。", interactive: nil),
                LearnSection(id: "sr2", heading: "限价单", body: "只有价格达到你设定的限价才成交。", callout: "挂单在账户「挂单」列表。", analogy: "挂标价等买家。", interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "srq1", question: "想立即成交应优先选？", options: ["限价单", "市价单", "只看不交易", "强平单"], correctIndex: 1, explanation: "市价单优先速度。")
            ],
            relatedTab: .trade,
            taskIDs: ["task-strategy-orders-1", "task-strategy-orders-2"],
            termIDs: ["term-market-order", "term-limit-order", "term-slippage", "term-maker-taker"],
            difficulty: .beginner
        ),

        // 如何读懂盈亏？
        LearnLesson(
            id: "strategy-pnl",
            track: .strategy,
            title: "如何读懂盈亏？",
            durationMinutes: 3,
            summary: "账户页展示总盈亏、收益率、胜率与历史成交。",
            sections: [
                LearnSection(id: "sr3", heading: "平仓后盈亏", body: "平仓后盈亏计入总盈亏与余额。", callout: "持仓页可点「平仓」结束练习。", analogy: "结算后写入成绩。", interactive: nil)
            ],
            quiz: [
            ],
            relatedTab: .portfolio,
            taskIDs: ["task-strategy-pnl-1"],
            termIDs: ["term-pnl", "term-unrealized", "term-realized"],
            difficulty: .beginner
        ),

        // 止损（上）
        LearnLesson(
            id: "strategy-stoploss",
            track: .strategy,
            title: "止损（上）",
            durationMinutes: 5,
            summary: "止损类型：固定止损、跟踪止损、技术位止损。",
            sections: [
                LearnSection(id: "sr4", heading: "固定止损", body: "设定一个固定价格或固定百分比，触及即平仓。最简单、最常用。", callout: "例如：入场价 -5% 作为止损。", analogy: "像汽车的保险杠，撞到就停。", interactive: nil),
                LearnSection(id: "sr5", heading: "跟踪止损", body: "跟随价格有利方向移动而动态调整的止损。价格上涨，止损价也上移；价格下跌到止损位才触发。", callout: "跟踪止损让利润奔跑，但锁住大部分。", analogy: "像牵狗绳，狗往前跑绳也松，但狗回头超过绳长就拉回来。", interactive: nil),
                LearnSection(id: "sr6", heading: "技术位止损", body: "根据支撑位、阻力位、均线等技术位设定止损。", callout: "技术位止损通常更合理，因为市场的共识在这些位置。", analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "srq2", question: "跟踪止损的主要作用是？", options: ["固定亏损", "让利润奔跑同时锁定部分", "降低杠杆", "增加仓位"], correctIndex: 1, explanation: "跟踪止损跟随价格移动，既保护利润又允许继续盈利。")
            ],
            relatedTab: .trade,
            taskIDs: ["task-strategy-stoploss-1", "task-strategy-stoploss-2"],
            termIDs: ["term-stop-loss", "term-stop-market", "term-stop-limit", "term-trailing-stop"],
            difficulty: .beginner
        ),

        // 止损（下）
        LearnLesson(
            id: "strategy-stoploss-2",
            track: .strategy,
            title: "止损（下）",
            durationMinutes: 5,
            summary: "止损心理、常见错误、止损与仓位管理结合。",
            sections: [
                LearnSection(id: "sr7", heading: "止损心理", body: "设置止损容易，执行止损难。很多交易者取消止损或扩大止损，最终亏更多。", callout: "止损是承认错误的勇气。", analogy: "像戒烟：知道要戒，但总是\"再抽最后一根\"。", interactive: nil),
                LearnSection(id: "sr8", heading: "止损与仓位管理结合", body: "止损距离远时，仓位要小；止损距离近时，仓位可以大。但 R/R 必须合理。", callout: "好的止损不仅是价格，更是仓位管理的一部分。", analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "srq3", question: "常见止损错误是？", options: ["严格执行", "取消止损扩大亏损", "止损太近", "从不止损"], correctIndex: 1, explanation: "取消止损或扩大止损是最常见的大亏原因。")
            ],
            relatedTab: .trade,
            taskIDs: [],
            termIDs: ["term-stop-loss"],
            difficulty: .beginner
        ),

        // 止盈策略
        LearnLesson(
            id: "strategy-takeprofit",
            track: .strategy,
            title: "止盈策略",
            durationMinutes: 5,
            summary: "目标止盈、分批止盈、移动止盈、R/R 止盈。",
            sections: [
                LearnSection(id: "sr9", heading: "目标止盈", body: "设定一个目标价格，达到即平仓。简单直接，但可能错过更大行情。", callout: "目标止盈适合有明确阻力位的交易。", analogy: nil, interactive: nil),
                LearnSection(id: "sr10", heading: "分批止盈", body: "在多个目标价位分批平仓。例如 50% 仓位在 1:2 R/R 平，剩余在 1:4 R/R 平。", callout: "分批止盈既锁定利润，又保留部分敞口。", analogy: "像钓鱼：先拉一条小的上来，大的继续等。", interactive: nil),
                LearnSection(id: "sr11", heading: "移动止盈", body: "随着价格有利移动，逐步上移止盈位。比跟踪止损更宽松，给行情更大空间。", callout: "移动止盈适合趋势跟踪策略。", analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "srq4", question: "分批止盈的优势是？", options: ["全部利润最大化", "锁定部分利润同时保留敞口", "减少手续费", "不需要止损"], correctIndex: 1, explanation: "分批止盈既安全又有机会。")
            ],
            relatedTab: .trade,
            taskIDs: ["task-strategy-takeprofit-1"],
            termIDs: ["term-take-profit"],
            difficulty: .beginner
        ),

        // 组合策略：一个完整交易计划
        LearnLesson(
            id: "strategy-plan",
            track: .strategy,
            title: "组合策略：一个完整交易计划",
            durationMinutes: 6,
            summary: "包含入场条件、仓位大小、止损、止盈、复盘的完整决策框架。",
            sections: [
                LearnSection(id: "sr12", heading: "交易计划模板", body: "1. 入场条件（为什么现在买？） 2. 仓位大小（冒多少风险？） 3. 止损（错了亏多少？） 4. 止盈（对了赚多少？） 5. 时间框架（持有多久？）", callout: "在下单前必须写清楚这 5 点。", analogy: nil, interactive: nil),
                LearnSection(id: "sr13", heading: "执行与复盘", body: "计划的作用是\"事前决定一切\"。执行时不需要思考，只需按规则操作。盘后复盘：实际 vs 计划，情绪记录，改进点。", callout: "没有复盘的交易计划是不完整的。", analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "srq5", question: "交易计划的核心要素不包括？", options: ["入场条件", "仓位大小", "止损止盈", "预测明天新闻"], correctIndex: 3, explanation: "交易计划基于已知信息，不预测不可控事件。")
            ],
            relatedTab: .trade,
            taskIDs: ["task-strategy-plan-1"],
            termIDs: ["term-trading-plan", "term-trend-following", "term-breakout", "term-support-resistance"],
            difficulty: .beginner
        ),

        // FOMO 与恐惧
        LearnLesson(
            id: "psychology-fomo",
            track: .psychology,
            title: "FOMO 与恐惧",
            durationMinutes: 5,
            summary: "识别 FOMO、追涨杀跌陷阱、如何控制恐惧。",
            sections: [
                LearnSection(id: "py1", heading: "FOMO 是什么", body: "Fear Of Missing Out。害怕错过上涨而冲动买入，通常买在最高点。", callout: "FOMO 是交易者最大的敌人之一。", analogy: "像看到排队买奶茶的人多了，你怕卖完就冲过去买，结果发现很难喝。", interactive: nil),
                LearnSection(id: "py2", heading: "恐惧与报复性交易", body: "亏损后恐惧导致提前割肉；或报复性交易试图翻本，结果越亏越多。", callout: "亏损后最好的做法是停下来，而不是加大赌注。", analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "pyq1", question: "FOMO 通常导致？", options: ["理性买入", "冲动买在高点", "严格执行计划", "忽略止损"], correctIndex: 1, explanation: "FOMO 是怕错过而冲动追高。"),
                LearnQuizItem(id: "pyq2", question: "报复性交易通常？", options: ["减少亏损", "扩大亏损", "稳定盈利", "不影响账户"], correctIndex: 1, explanation: "报复性交易是情绪失控，通常越亏越多。")
            ],
            relatedTab: .learn,
            taskIDs: ["task-psychology-fomo-1"],
            termIDs: ["term-fomo", "term-fear", "term-revenge-trading"],
            difficulty: .beginner
        ),

        // 交易纪律与计划
        LearnLesson(
            id: "psychology-discipline",
            track: .psychology,
            title: "交易纪律与计划",
            durationMinutes: 5,
            summary: "为什么需要计划、计划模板、执行纪律。",
            sections: [
                LearnSection(id: "py3", heading: "纪律是盔甲", body: "没有纪律，即使有好策略也会失败。纪律让你在情绪波动时依然按规则操作。", callout: "设定止损后，即使\"觉得会反弹\"，也严格执行。", analogy: nil, interactive: nil),
                LearnSection(id: "py4", heading: "过度交易", body: "交易过于频繁通常由情绪驱动或缺乏耐心。好的交易机会很少，大部分时间是等待。", callout: "一天交易 20 次通常不如一天交易 2 次。", analogy: "像狙击手：99% 的时间在瞄准，1% 的时间扣扳机。", interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "pyq3", question: "交易纪律的核心是？", options: ["凭感觉交易", "严格执行计划", "每天交易多次", "追涨杀跌"], correctIndex: 1, explanation: "纪律 = 按规则执行，不因情绪改变。")
            ],
            relatedTab: .trade,
            taskIDs: ["task-psychology-discipline-1"],
            termIDs: ["term-discipline", "term-trading-plan", "term-overtrading"],
            difficulty: .beginner
        ),

        // 复盘习惯
        LearnLesson(
            id: "psychology-journaling",
            track: .psychology,
            title: "复盘习惯",
            durationMinutes: 5,
            summary: "交易日志、数据复盘、从错误中学习。",
            sections: [
                LearnSection(id: "py5", heading: "交易日志", body: "记录每笔交易的决策过程、情绪状态、结果和复盘笔记。没有日志，你不知道自己重复犯什么错误。", callout: "日志模板：日期/币种/方向/入场理由/情绪/结果/改进点。", analogy: "像日记：记录今天做了什么、为什么、下次怎么做得更好。", interactive: nil),
                LearnSection(id: "py6", heading: "确认偏误", body: "只关注支持自己观点的信息，忽略反面证据。看涨时只看利好，忽略利空。", callout: "主动寻找反面证据，是克服确认偏误的方法。", analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "pyq4", question: "交易日志的主要作用是？", options: ["炫耀盈利", "识别重复错误", "预测未来", "减少交易次数"], correctIndex: 1, explanation: "日志帮你发现重复错误模式。")
            ],
            relatedTab: .portfolio,
            taskIDs: ["task-psychology-journaling-1"],
            termIDs: ["term-journaling", "term-confirmation-bias"],
            difficulty: .beginner
        ),

        // 长期心态与持续学习
        LearnLesson(
            id: "psychology-mindset",
            track: .psychology,
            title: "长期心态与持续学习",
            durationMinutes: 4,
            summary: "市场永远有机会、持续学习、风险管理是生存。",
            sections: [
                LearnSection(id: "py7", heading: "市场永远有机会", body: "错过一次机会没关系，市场永远有新机会。不要因为错过而 FOMO，不要因为亏损而报复。", callout: "保住本金，永远有机会。亏光本金，游戏结束。", analogy: nil, interactive: nil),
                LearnSection(id: "py8", heading: "持续学习", body: "交易是一辈子的技能。市场在不断变化，策略需要更新，心态需要修炼。", callout: "把每笔交易当作学习，而不是赌博。", analogy: nil, interactive: nil)
            ],
            quiz: [
                LearnQuizItem(id: "pyq5", question: "交易中最重要的是？", options: ["赚一次大钱", "保住本金持续学习", "预测市场", "使用高杠杆"], correctIndex: 1, explanation: "本金是继续游戏的本钱，持续学习是长期盈利的基石。")
            ],
            relatedTab: .learn,
            taskIDs: ["task-psychology-mindset-1"],
            termIDs: [],
            difficulty: .beginner
        ),
    ]

    static func lessons(in track: LearnTrack) -> [LearnLesson] {
        lessons.filter { $0.track == track }
    }

    static func lesson(id: String) -> LearnLesson? {
        lessons.first { $0.id == id }
    }

    static var totalLessons: Int { lessons.count }
    static var totalTracks: Int { LearnTrack.allCases.count }
}
