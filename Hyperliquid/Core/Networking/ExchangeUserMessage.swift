//
//  ExchangeUserMessage.swift
//  Hyperliquid
//
//  Maps Hyperliquid exchange rejections to user-facing messages while keeping
//  the raw exchange text available for live QA and official web comparison.
//

import Foundation

nonisolated enum ExchangeUserMessage {
    static func summary(for rawMessage: String) -> String {
        let raw = rawMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else {
            return "交易被拒。请检查订单参数后重试。"
        }

        if let match = rule(for: raw) {
            return "\(match.title): \(match.guidance) 原始返回: \(raw)"
        }

        return "交易被拒: \(raw)"
    }

    private static func rule(for raw: String) -> ExchangeMessageRule? {
        let normalized = raw.lowercased()

        return rules.first { rule in
            rule.keywords.contains { normalized.contains($0) }
        }
    }

    private static let rules: [ExchangeMessageRule] = [
        ExchangeMessageRule(
            keywords: ["insufficient margin", "perpmargin"],
            title: "保证金不足",
            guidance: "降低数量、降低杠杆风险、补充保证金，或切到只减仓。"
        ),
        ExchangeMessageRule(
            keywords: ["insufficient spot balance"],
            title: "现货余额不足",
            guidance: "检查现货余额和交易方向。"
        ),
        ExchangeMessageRule(
            keywords: ["minimum value of $10", "minimum value of 10", "mintradentl", "mintradespotntl"],
            title: "订单价值过小",
            guidance: "开仓或增仓订单需要满足 Hyperliquid 最小名义价值要求。"
        ),
        ExchangeMessageRule(
            keywords: ["tick size", "divisible by tick", "tick"],
            title: "价格精度不合法",
            guidance: "按当前交易对 tick size 调整价格后重试。"
        ),
        ExchangeMessageRule(
            keywords: ["reduce only", "reduceonly", "would increase position", "non-reduce-only tp/sl"],
            title: "只减仓方向不合法",
            guidance: "检查当前仓位方向和数量；TP/SL 必须是只减仓。"
        ),
        ExchangeMessageRule(
            keywords: ["post only", "badalopx", "immediately matched"],
            title: "Post Only 会立即成交",
            guidance: "调低买价或调高卖价，避免订单吃单。"
        ),
        ExchangeMessageRule(
            keywords: ["could not immediately match", "ioccancel"],
            title: "IOC 未成交",
            guidance: "订单无法立即匹配，可调高滑点/价格或改用限价挂单。"
        ),
        ExchangeMessageRule(
            keywords: ["invalid tp/sl", "badtriggerpx"],
            title: "TP/SL 触发价不合法",
            guidance: "检查触发价相对当前价格和仓位方向是否合理。"
        ),
        ExchangeMessageRule(
            keywords: ["no liquidity available", "marketordernoliquidity"],
            title: "市场单流动性不足",
            guidance: "降低数量、提高滑点，或改用限价单。"
        ),
        ExchangeMessageRule(
            keywords: ["open interest", "openinterestincrease", "open interest is capped", "interest cap"],
            title: "持仓量限制",
            guidance: "当前市场 OI 限制触发，减少开仓数量或等待限制解除。"
        ),
        ExchangeMessageRule(
            keywords: ["too far from oracle", "oracle"],
            title: "价格偏离预言机过远",
            guidance: "把价格调回接近标记价/预言机价格的范围。"
        ),
        ExchangeMessageRule(
            keywords: ["margin tier", "perpmaxposition", "exceed margin tier"],
            title: "仓位超过当前杠杆上限",
            guidance: "降低订单数量或调整杠杆/保证金模式。"
        ),
        ExchangeMessageRule(
            keywords: ["never placed", "already canceled", "filled", "missingorder"],
            title: "订单已不存在",
            guidance: "该订单可能已成交、已撤销，或从未成功挂出；请刷新订单列表。"
        ),
        ExchangeMessageRule(
            keywords: ["nonce", "already used", "too old"],
            title: "Nonce 无效",
            guidance: "重新提交一次；如果持续出现，请检查设备时间。"
        ),
        ExchangeMessageRule(
            keywords: ["expiresafter", "expires after", "stale", "expired"],
            title: "签名动作已过期",
            guidance: "重新确认并提交，App 会生成新的过期时间。"
        ),
        ExchangeMessageRule(
            keywords: ["signature", "invalid signer", "agent", "not approved"],
            title: "签名或 Agent 授权无效",
            guidance: "检查 Agent 是否已由主钱包授权，并确认当前网络和账户地址正确。"
        )
    ]
}

nonisolated private struct ExchangeMessageRule {
    let keywords: [String]
    let title: String
    let guidance: String
}
