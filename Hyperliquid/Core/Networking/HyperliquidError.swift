//
//  HyperliquidError.swift
//  Hyperliquid
//

import Foundation

enum HyperliquidError: LocalizedError {
    case transport(String)
    case http(status: Int, message: String)
    case decoding(String)
    case exchange(String)
    case signing(String)
    case notImplemented(String)

    var errorDescription: String? {
        switch self {
        case .transport(let m): return "网络错误: \(m)"
        case .http(let status, let m): return "服务器返回 \(status): \(m)"
        case .decoding(let m): return "响应解析失败: \(m)"
        case .exchange(let m): return ExchangeUserMessage.summary(for: m)
        case .signing(let m): return "签名失败: \(m)"
        case .notImplemented(let m): return "尚未实现: \(m)"
        }
    }
}
