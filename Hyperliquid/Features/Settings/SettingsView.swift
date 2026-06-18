//
//  SettingsView.swift
//  Hyperliquid
//
//  Hyperliquid-style account/security settings. This sheet owns network
//  selection, read-only account context, and approved agent key import.
//

import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var wallet: WalletManager
    @StateObject private var walletConnect = WalletConnectSessionCoordinator()
    @AppStorage("hl_environment") private var environmentRaw = HyperliquidEnvironment.mainnet.rawValue
    @State private var addressText = ""
    @State private var agentKeyText = ""
    @State private var agentNameText = "Hyper iOS"
    @State private var agentValidityDaysText = "30"
    @State private var approvalSignatureText = ""
    @State private var approveDraft: ApproveAgentDraft?
    @State private var isSubmittingApproveAgent = false
    @State private var isSubmittingWalletConnectApprove = false
    @State private var isSubmittingScheduleCancel = false
    @State private var walletError: String?
    @State private var successMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: HLSpacing.md) {
                    SettingsStatusCard(
                        statusTitle: walletStatusTitle,
                        statusDetail: walletStatusDetail,
                        statusColor: walletStatusColor,
                        environmentName: currentEnvironment.displayName
                    )

                    networkSection
                    accountSection
                    agentSection
                    tradingProtectionSection
                    aboutSection
                }
                .padding(HLSpacing.md)
            }
            .scrollIndicators(.hidden)
            .background(HLColor.background)
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                    .foregroundStyle(HLColor.mint)
                }
            }
            .onAppear {
                addressText = wallet.accountAddress ?? ""
                walletConnect.configureIfPossible(walletConnectConfiguration)
            }
            .onChange(of: environmentRaw) { _, _ in
                invalidateApproveDraft()
            }
            .onChange(of: agentNameText) { _, _ in
                invalidateApproveDraft()
            }
            .onChange(of: agentValidityDaysText) { _, _ in
                invalidateApproveDraft()
            }
            .alert("Wallet", isPresented: Binding(
                get: { walletError != nil || successMessage != nil },
                set: {
                    if !$0 {
                        walletError = nil
                        successMessage = nil
                    }
                }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(walletError ?? successMessage ?? "")
            }
        }
    }

    private var networkSection: some View {
        SettingsPanel(title: "网络") {
            Picker("Environment", selection: $environmentRaw) {
                ForEach(HyperliquidEnvironment.allCases) { env in
                    Text(env.displayName).tag(env.rawValue)
                }
            }
            .pickerStyle(.segmented)
            .tint(HLColor.mint)

            SettingsFootnote("切换网络会重建行情、账户和交易服务。真实写入仍只允许在 Testnet 且 agentReady 时提交。")
        }
    }

    private var accountSection: some View {
        SettingsPanel(title: "主账户") {
            SettingsValueRow(title: "当前账户", value: wallet.accountAddress.map(shortAddress) ?? "未连接")

            TextField("0x funded account address", text: $addressText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.system(size: 14, weight: .regular, design: .monospaced))
                .foregroundStyle(HLColor.textPrimary)
                .padding(.horizontal, HLSpacing.sm)
                .frame(height: 44)
                .background(HLColor.background, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                .overlay {
                    RoundedRectangle(cornerRadius: HLRadius.sm)
                        .stroke(HLColor.separator, lineWidth: 1)
                }

            HStack(spacing: HLSpacing.sm) {
                SettingsActionButton(title: "保存只读", systemImage: "eye", isPrimary: true) {
                    saveAddress()
                }
                .disabled(addressText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                SettingsActionButton(title: "断开", systemImage: "xmark.circle", isDestructive: true) {
                    resetWallet()
                }
                .disabled(wallet.accountAddress == nil && addressText.isEmpty)
            }

            SettingsFootnote("这里只保存主账户地址用于读取仓位、余额、订单和成交；不会要求主钱包私钥。")
        }
    }

    private var agentSection: some View {
        SettingsPanel(title: "Agent 钱包") {
            SettingsValueRow(title: "签名状态", value: agentStatusText, valueColor: walletStatusColor)
            if let pendingAgentAddress = wallet.pendingAgentAddress {
                SettingsValueRow(title: "待授权 Agent", value: shortAddress(pendingAgentAddress), valueColor: HLColor.warning)
            }

            SecureField("0x agent private key", text: $agentKeyText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.system(size: 14, weight: .regular, design: .monospaced))
                .foregroundStyle(HLColor.textPrimary)
                .privacySensitive()
                .padding(.horizontal, HLSpacing.sm)
                .frame(height: 44)
                .background(HLColor.background, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                .overlay {
                    RoundedRectangle(cornerRadius: HLRadius.sm)
                        .stroke(HLColor.separator, lineWidth: 1)
                }

            HStack(spacing: HLSpacing.sm) {
                SettingsActionButton(title: "生成 Agent", systemImage: "plus", isPrimary: !hasPendingAgent && !isAgentReady) {
                    generatePendingAgent()
                }
                .disabled(addressText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                SettingsActionButton(title: "导入 Agent", systemImage: "key", isPrimary: true) {
                    importAgentKey()
                }
                .disabled(agentKeyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                          addressText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if hasPendingAgent {
                pendingApproveAgentControls
            }

            walletConnectSection

            HStack(spacing: HLSpacing.sm) {
                SettingsActionButton(title: "清除 Agent", systemImage: "trash", isDestructive: true) {
                    clearAgentKey()
                }
                .disabled(!isAgentReady)

                SettingsActionButton(title: "清除待授权", systemImage: "xmark.circle", isDestructive: true) {
                    clearPendingAgent()
                }
                .disabled(!hasPendingAgent)
            }

            SettingsWarning(
                "生成 Agent 后必须由主钱包签名 approveAgent 并成功提交到 Hyperliquid，才会进入 agentReady。这里不会再用“已授权”按钮做本地假激活；当前 App 内提交仅限 Testnet。"
            )
        }
    }

    private var pendingApproveAgentControls: some View {
        VStack(alignment: .leading, spacing: HLSpacing.sm) {
            TextField("Agent name", text: $agentNameText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(HLColor.textPrimary)
                .padding(.horizontal, HLSpacing.sm)
                .frame(height: 44)
                .background(HLColor.background, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                .overlay {
                    RoundedRectangle(cornerRadius: HLRadius.sm)
                        .stroke(HLColor.separator, lineWidth: 1)
                }

            TextField("Agent 有效天数", text: $agentValidityDaysText)
                .keyboardType(.numberPad)
                .font(.system(size: 14, weight: .regular, design: .monospaced))
                .foregroundStyle(HLColor.textPrimary)
                .padding(.horizontal, HLSpacing.sm)
                .frame(height: 44)
                .background(HLColor.background, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                .overlay {
                    RoundedRectangle(cornerRadius: HLRadius.sm)
                        .stroke(HLColor.separator, lineWidth: 1)
                }

            if let approveDraft {
                SettingsValueRow(
                    title: "授权 Nonce",
                    value: String(approveDraft.nonce),
                    valueColor: HLColor.warning
                )
                SettingsValueRow(
                    title: "签名数据有效期",
                    value: approveDraft.expirationSummary,
                    valueColor: approveDraft.isExpired() ? HLColor.down : HLColor.warning
                )
                SettingsValueRow(
                    title: "Agent 到期",
                    value: agentExpirationSummary,
                    valueColor: HLColor.warning
                )
            }

            HStack(spacing: HLSpacing.sm) {
                SettingsActionButton(title: "复制地址", systemImage: "doc.on.doc") {
                    copyPendingAgentAddress()
                }

                SettingsActionButton(title: "复制签名数据", systemImage: "signature", isPrimary: true) {
                    copyApproveAgentTypedData()
                }
                .disabled(currentEnvironment != .testnet)
            }

            HStack(spacing: HLSpacing.sm) {
                SettingsActionButton(title: "复制 Action", systemImage: "curlybraces") {
                    copyApproveAgentAction()
                }
                .disabled(approveDraft == nil)

                SettingsActionButton(
                    title: isSubmittingApproveAgent ? "提交中" : "提交授权",
                    systemImage: "paperplane",
                    isPrimary: true
                ) {
                    submitApproveAgent()
                }
                .disabled(approveDraft == nil ||
                          approvalSignatureText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                          isSubmittingApproveAgent ||
                          currentEnvironment != .testnet)
            }

            TextEditor(text: $approvalSignatureText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.system(size: 12, weight: .regular, design: .monospaced))
                .foregroundStyle(HLColor.textPrimary)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, HLSpacing.xs)
                .padding(.vertical, HLSpacing.xs)
                .frame(minHeight: 92)
                .background(HLColor.background, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                .overlay {
                    RoundedRectangle(cornerRadius: HLRadius.sm)
                        .stroke(HLColor.separator, lineWidth: 1)
                }
                .overlay(alignment: .topLeading) {
                    if approvalSignatureText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("粘贴主钱包签名 JSON: {\"r\":\"0x...\",\"s\":\"0x...\",\"v\":27}")
                            .font(.system(size: 12, weight: .regular))
                            .foregroundStyle(HLColor.textTertiary)
                            .padding(.horizontal, HLSpacing.sm)
                            .padding(.vertical, HLSpacing.sm)
                            .allowsHitTesting(false)
                    }
                }

            SettingsFootnote(
                "流程:复制签名数据 -> 用主钱包按 EIP-712 签名 -> 粘贴 {r,s,v} 或 65-byte hex -> 提交授权。Agent 名称会附带 valid_until 到期时间;签名数据过期后必须重新复制生成新 nonce。只有 /exchange 返回 ok 后才会把待授权 Agent 写入 Keychain。"
            )
        }
    }

    private var walletConnectSection: some View {
        VStack(alignment: .leading, spacing: HLSpacing.sm) {
            SettingsValueRow(
                title: "WalletConnect",
                value: walletConnectReadiness.title,
                valueColor: walletConnectReadiness.isReady ? HLColor.mint : HLColor.warning
            )
            SettingsValueRow(
                title: "WC Session",
                value: walletConnect.state.title,
                valueColor: walletConnectStateColor
            )

            SettingsFootnote(walletConnect.state.detail)

            HStack(spacing: HLSpacing.sm) {
                if walletConnect.state.isConnected {
                    SettingsActionButton(title: "断开 WC", systemImage: "xmark.circle", isDestructive: true) {
                        walletConnect.disconnect()
                    }
                } else {
                    SettingsActionButton(title: "连接钱包", systemImage: "link", isPrimary: true) {
                        walletConnect.connect(configuration: walletConnectConfiguration)
                    }
                    .disabled(!walletConnectReadiness.isReady || isWalletConnectBusy)
                }

                if walletConnect.pairingURI != nil {
                    SettingsActionButton(title: "复制 Pairing", systemImage: "qrcode") {
                        walletConnect.copyPairingURIToPasteboard()
                        successMessage = "WalletConnect pairing URI copied."
                    }
                }
            }

            if hasPendingAgent {
                HStack(spacing: HLSpacing.sm) {
                    SettingsActionButton(
                        title: isSubmittingWalletConnectApprove ? "签名中" : "WC 签名提交",
                        systemImage: "wallet.pass",
                        isPrimary: true
                    ) {
                        submitApproveAgentWithWalletConnect()
                    }
                    .disabled(!canSubmitWalletConnectApprove)

                    SettingsActionButton(title: "复制 WC 请求", systemImage: "wallet.pass") {
                        copyWalletConnectApproveRequest()
                    }
                    .disabled(approveDraft == nil || wallet.accountAddress == nil)
                }
            }

            SettingsFootnote(walletConnectReadiness.detail)
        }
        .padding(.top, HLSpacing.xs)
    }

    private var tradingProtectionSection: some View {
        SettingsPanel(title: "交易保护") {
            SettingsValueRow(title: "计划全撤", value: scheduleCancelStatusText, valueColor: scheduleCancelStatusColor)

            HStack(spacing: HLSpacing.sm) {
                SettingsActionButton(
                    title: isSubmittingScheduleCancel ? "提交中" : "60秒后全撤",
                    systemImage: "timer",
                    isPrimary: true
                ) {
                    submitScheduleCancel(secondsFromNow: 60)
                }
                .disabled(!canSubmitSignedTestnetAction || isSubmittingScheduleCancel)

                SettingsActionButton(
                    title: "取消保护",
                    systemImage: "timer.circle",
                    isDestructive: true
                ) {
                    clearScheduleCancel()
                }
                .disabled(!canSubmitSignedTestnetAction || isSubmittingScheduleCancel)
            }

            SettingsWarning(
                "scheduleCancel 是 Hyperliquid 官方的 dead-man's-switch:设置后到点自动撤全部挂单;取消保护会清除已设置的计划。每次提交都需要 Agent 签名和生物识别。"
            )

            if !canSubmitSignedTestnetAction {
                SettingsFootnote(scheduleCancelBlockingReason)
            }
        }
    }

    private var aboutSection: some View {
        SettingsPanel(title: "关于") {
            SettingsValueRow(title: "版本", value: appVersion)

            Link(destination: URL(string: "https://hyperliquid.gitbook.io/hyperliquid-docs")!) {
                HStack {
                    Label("Hyperliquid Docs", systemImage: "doc.text")
                    Spacer()
                    Image(systemName: "arrow.up.right")
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(HLColor.mint)
                .frame(height: 34)
            }
        }
    }

    private var currentEnvironment: HyperliquidEnvironment {
        HyperliquidEnvironment(rawValue: environmentRaw) ?? .mainnet
    }

    private var walletStatusTitle: String {
        switch wallet.state {
        case .locked: return "未连接"
        case .readOnly: return "只读模式"
        case .agentReady: return "Agent Ready"
        }
    }

    private var walletStatusDetail: String {
        switch wallet.state {
        case .locked:
            return "添加主账户地址以读取账户数据。"
        case .readOnly(let address):
            return "\(shortAddress(address)) · 无签名权限"
        case .agentReady(let address):
            return "\(shortAddress(address)) · Testnet 可签名"
        }
    }

    private var walletStatusColor: Color {
        switch wallet.state {
        case .locked: return HLColor.textSecondary
        case .readOnly: return HLColor.warning
        case .agentReady: return HLColor.mint
        }
    }

    private var isAgentReady: Bool {
        if case .agentReady = wallet.state { return true }
        return false
    }

    private var hasPendingAgent: Bool {
        wallet.pendingAgentAddress != nil
    }

    private var canSubmitSignedTestnetAction: Bool {
        currentEnvironment == .testnet && isAgentReady
    }

    private var walletConnectReadiness: WalletConnectReadiness {
        WalletConnectReadiness.evaluate(configuration: walletConnectConfiguration)
    }

    private var walletConnectConfiguration: WalletConnectConfiguration? {
        WalletConnectConfiguration.fromInfoDictionary(Bundle.main.infoDictionary ?? [:])
    }

    private var walletConnectStateColor: Color {
        switch walletConnect.state {
        case .connected:
            return HLColor.mint
        case .failed, .unavailable:
            return HLColor.down
        case .pairing, .connecting, .configuring, .signing:
            return HLColor.warning
        case .idle:
            return HLColor.textSecondary
        }
    }

    private var isWalletConnectBusy: Bool {
        switch walletConnect.state {
        case .configuring, .connecting, .signing:
            return true
        default:
            return false
        }
    }

    private var canSubmitWalletConnectApprove: Bool {
        currentEnvironment == .testnet &&
        hasPendingAgent &&
        walletConnectReadiness.isReady &&
        walletConnect.state.isConnected &&
        wallet.accountAddress != nil &&
        !isSubmittingWalletConnectApprove &&
        !isSubmittingApproveAgent
    }

    private var scheduleCancelStatusText: String {
        canSubmitSignedTestnetAction ? "可提交" : "不可用"
    }

    private var scheduleCancelStatusColor: Color {
        canSubmitSignedTestnetAction ? HLColor.mint : HLColor.warning
    }

    private var scheduleCancelBlockingReason: String {
        if currentEnvironment != .testnet {
            return "计划全撤当前只允许 Testnet。Mainnet 写入会在 Testnet QA 全绿后再开放。"
        }
        if !isAgentReady {
            return "需要先完成 Agent 授权并进入 agentReady，才可以提交计划全撤。"
        }
        return ""
    }

    private var agentStatusText: String {
        isAgentReady ? "已导入 Keychain" : "未配置"
    }

    private var parsedAgentValidityDays: Int? {
        let normalized = agentValidityDaysText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return nil }
        return Int(normalized)
    }

    private var agentExpirationSummary: String {
        guard let days = parsedAgentValidityDays, days > 0 else { return "未设置" }
        let expiration = Date().addingTimeInterval(TimeInterval(days) * 24 * 60 * 60)
        return expiration.formatted(date: .numeric, time: .omitted)
    }

    private func saveAddress() {
        do {
            try wallet.setMainAddress(addressText)
            addressText = wallet.accountAddress ?? addressText
            successMessage = "Read-only account saved."
        } catch {
            walletError = error.localizedDescription
        }
    }

    private func importAgentKey() {
        do {
            try wallet.importAgentPrivateKey(agentKeyText, mainAddress: addressText)
            addressText = wallet.accountAddress ?? addressText
            agentKeyText = ""
            successMessage = "Agent key imported to device-only Keychain."
        } catch {
            walletError = error.localizedDescription
        }
    }

    private func generatePendingAgent() {
        do {
            let agentAddress = try wallet.generatePendingAgentKey(mainAddress: addressText)
            invalidateApproveDraft()
            addressText = wallet.accountAddress ?? addressText
            UIPasteboard.general.string = agentAddress
            successMessage = "Generated pending agent \(shortAddress(agentAddress)). Address copied for external approveAgent."
        } catch {
            walletError = error.localizedDescription
        }
    }

    private func copyPendingAgentAddress() {
        guard let address = wallet.pendingAgentAddress else { return }
        UIPasteboard.general.string = address
        successMessage = "Pending agent address copied."
    }

    private func copyApproveAgentTypedData() {
        do {
            let draft = try makeApproveDraft()
            approveDraft = draft
            UIPasteboard.general.string = draft.typedDataJSONString
            successMessage = "approveAgent EIP-712 typed data copied. Sign this exact payload with the main wallet."
        } catch {
            walletError = error.localizedDescription
        }
    }

    private func copyApproveAgentAction() {
        guard let approveDraft else {
            walletError = "Copy the approveAgent signing data first so the nonce is fixed."
            return
        }
        UIPasteboard.general.string = approveDraft.actionJSONString
        successMessage = "approveAgent exchange action copied for review."
    }

    private func copyWalletConnectApproveRequest() {
        guard let approveDraft else {
            walletError = "Copy the approveAgent signing data first so the nonce is fixed."
            return
        }
        guard let accountAddress = wallet.accountAddress else {
            walletError = "Save the main account address before building a WalletConnect signing request."
            return
        }

        do {
            let request = try WalletConnectApprovalRequest(accountAddress: accountAddress, draft: approveDraft)
            UIPasteboard.general.string = request.jsonString
            successMessage = "WalletConnect eth_signTypedData_v4 approveAgent request copied for integration review."
        } catch {
            walletError = error.localizedDescription
        }
    }

    private func submitApproveAgent() {
        guard currentEnvironment == .testnet else {
            walletError = "App 内 approveAgent 提交目前限制在 Testnet。Mainnet 需等 Testnet QA 全绿后再开放。"
            return
        }
        guard let approveDraft else {
            walletError = "Copy the approveAgent signing data first so the nonce is fixed."
            return
        }
        guard !approveDraft.isExpired() else {
            invalidateApproveDraft()
            walletError = "approveAgent 签名数据已过期。请重新复制签名数据并让主钱包签名。"
            return
        }

        isSubmittingApproveAgent = true
        Task {
            do {
                let signature = try EIP712Signature.parse(approvalSignatureText)
                let exchange = ExchangeService(environment: currentEnvironment, signer: wallet)
                let response = try await exchange.approveAgent(approveDraft, signature: signature)
                try wallet.activatePendingAgentKeyAfterExchangeApproval()
                approvalSignatureText = ""
                self.approveDraft = nil
                successMessage = "approveAgent accepted: \(response.userSummary). Agent key activated for Testnet trading."
            } catch {
                walletError = error.localizedDescription
            }
            isSubmittingApproveAgent = false
        }
    }

    private func submitApproveAgentWithWalletConnect() {
        guard currentEnvironment == .testnet else {
            walletError = "App 内 approveAgent 当前只允许 Testnet。"
            return
        }
        guard let accountAddress = wallet.accountAddress else {
            walletError = "Save the main account address before requesting WalletConnect signing."
            return
        }

        isSubmittingWalletConnectApprove = true
        Task {
            do {
                let draft: ApproveAgentDraft
                if let existingDraft = approveDraft, !existingDraft.isExpired() {
                    draft = existingDraft
                } else {
                    draft = try makeApproveDraft()
                    approveDraft = draft
                }

                let request = try WalletConnectApprovalRequest(accountAddress: accountAddress, draft: draft)
                let signatureText = try await walletConnect.requestApproveAgentSignature(request)
                let signature = try EIP712Signature.parse(signatureText)
                approvalSignatureText = signatureText

                let exchange = ExchangeService(environment: currentEnvironment, signer: wallet)
                let response = try await exchange.approveAgent(draft, signature: signature)
                try wallet.activatePendingAgentKeyAfterExchangeApproval()
                approvalSignatureText = ""
                approveDraft = nil
                successMessage = "WalletConnect approveAgent accepted: \(response.userSummary). Agent key activated for Testnet trading."
            } catch {
                walletError = error.localizedDescription
            }
            isSubmittingWalletConnectApprove = false
        }
    }

    private func submitScheduleCancel(secondsFromNow seconds: Int) {
        guard canSubmitSignedTestnetAction else {
            walletError = scheduleCancelBlockingReason
            return
        }

        isSubmittingScheduleCancel = true
        Task {
            do {
                let time = Int(Date().addingTimeInterval(TimeInterval(seconds)).timeIntervalSince1970 * 1000)
                let exchange = ExchangeService(environment: currentEnvironment, signer: wallet)
                let response = try await exchange.scheduleCancel(time: time)
                let formattedTime = Date(timeIntervalSince1970: TimeInterval(time) / 1000)
                    .formatted(date: .omitted, time: .standard)
                successMessage = "计划全撤已设置: \(formattedTime). \(response.userSummary)"
            } catch {
                walletError = error.localizedDescription
            }
            isSubmittingScheduleCancel = false
        }
    }

    private func clearScheduleCancel() {
        guard canSubmitSignedTestnetAction else {
            walletError = scheduleCancelBlockingReason
            return
        }

        isSubmittingScheduleCancel = true
        Task {
            do {
                let exchange = ExchangeService(environment: currentEnvironment, signer: wallet)
                let response = try await exchange.scheduleCancel(time: nil)
                successMessage = "计划全撤已取消: \(response.userSummary)"
            } catch {
                walletError = error.localizedDescription
            }
            isSubmittingScheduleCancel = false
        }
    }

    private func clearAgentKey() {
        do {
            try wallet.clearAgentKey()
            agentKeyText = ""
            successMessage = "Agent key removed. Account is now read-only."
        } catch {
            walletError = error.localizedDescription
        }
    }

    private func clearPendingAgent() {
        do {
            try wallet.clearPendingAgentKey()
            invalidateApproveDraft()
            successMessage = "Pending agent key removed."
        } catch {
            walletError = error.localizedDescription
        }
    }

    private func resetWallet() {
        do {
            try wallet.reset()
            addressText = ""
            agentKeyText = ""
            invalidateApproveDraft()
            successMessage = "Wallet context cleared."
        } catch {
            walletError = error.localizedDescription
        }
    }

    private func makeApproveDraft() throws -> ApproveAgentDraft {
        guard currentEnvironment == .testnet else {
            throw HyperliquidError.signing("App 内 approveAgent 当前只允许 Testnet。")
        }
        guard let pendingAgentAddress = wallet.pendingAgentAddress else {
            throw HyperliquidError.signing("Generate a pending agent first.")
        }
        guard let validityDays = parsedAgentValidityDays, validityDays > 0, validityDays <= 180 else {
            throw HyperliquidError.signing("Agent 有效天数必须在 1 到 180 天之间。")
        }
        let agentExpiration = Date().addingTimeInterval(TimeInterval(validityDays) * 24 * 60 * 60)
        let agentName = try ApproveAgentDraft.agentNameWithExpiration(
            baseName: agentNameText,
            validUntil: agentExpiration
        )
        return try ApproveAgentDraft(
            agentAddress: pendingAgentAddress,
            agentName: agentName,
            nonce: Int(Date().timeIntervalSince1970 * 1000),
            environment: currentEnvironment
        )
    }

    private func invalidateApproveDraft() {
        approveDraft = nil
        approvalSignatureText = ""
    }

    private func shortAddress(_ address: String) -> String {
        guard address.count > 12 else { return address }
        return "\(address.prefix(6))...\(address.suffix(4))"
    }

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "-"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "-"
        return "\(v) (\(b))"
    }
}

private struct SettingsStatusCard: View {
    let statusTitle: String
    let statusDetail: String
    let statusColor: Color
    let environmentName: String

    var body: some View {
        HStack(spacing: HLSpacing.md) {
            Image("HL symbol_white")
                .resizable()
                .scaledToFit()
                .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 5) {
                Text(statusTitle)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(HLColor.textPrimary)
                Text(statusDetail)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(HLColor.textSecondary)
                    .lineLimit(2)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: HLSpacing.xs) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 10, height: 10)
                Text(environmentName)
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(HLColor.mint)
            }
        }
        .padding(HLSpacing.md)
        .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.md))
        .overlay {
            RoundedRectangle(cornerRadius: HLRadius.md)
                .stroke(HLColor.separator, lineWidth: 1)
        }
    }
}

private struct SettingsPanel<Content: View>: View {
    let title: String
    let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: HLSpacing.sm) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(HLColor.textSecondary)

            VStack(spacing: HLSpacing.sm) {
                content
            }
            .padding(HLSpacing.md)
            .background(HLColor.surface, in: RoundedRectangle(cornerRadius: HLRadius.md))
            .overlay {
                RoundedRectangle(cornerRadius: HLRadius.md)
                    .stroke(HLColor.separator, lineWidth: 1)
            }
        }
    }
}

private struct SettingsValueRow: View {
    let title: String
    let value: String
    var valueColor: Color = HLColor.textPrimary

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(HLColor.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(height: 28)
    }
}

private struct SettingsActionButton: View {
    let title: String
    let systemImage: String
    var isPrimary = false
    var isDestructive = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 14, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .foregroundStyle(foreground)
                .background(background, in: RoundedRectangle(cornerRadius: HLRadius.sm))
                .overlay {
                    RoundedRectangle(cornerRadius: HLRadius.sm)
                        .stroke(stroke, lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
    }

    private var foreground: Color {
        if isPrimary { return HLColor.background }
        if isDestructive { return HLColor.down }
        return HLColor.textPrimary
    }

    private var background: Color {
        isPrimary ? HLColor.mint : HLColor.surfaceElevated
    }

    private var stroke: Color {
        isDestructive ? HLColor.down.opacity(0.35) : HLColor.separator
    }
}

private struct SettingsFootnote: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .regular))
            .foregroundStyle(HLColor.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct SettingsWarning: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        HStack(alignment: .top, spacing: HLSpacing.sm) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(HLColor.warning)
            Text(text)
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(HLColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(HLSpacing.sm)
        .background(HLColor.warning.opacity(0.08), in: RoundedRectangle(cornerRadius: HLRadius.sm))
    }
}
