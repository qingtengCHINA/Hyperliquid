//
//  VaultsView.swift
//  Hyperliquid
//
//  Placeholder for protocol & user vaults (deposit/withdraw, performance).
//

import SwiftUI

struct VaultsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            HLEmptyState(systemImage: "building.columns",
                         title: "Vaults",
                         message: "Browse and deposit into vaults here in a later phase.")
            .background(HLColor.background)
            .navigationTitle("Vaults")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                    .foregroundStyle(HLColor.mint)
                }
            }
        }
    }
}
