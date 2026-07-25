//
//  KeyboardHelpers.swift
//  HyperExchange
//
//  Shared keyboard-dismiss utilities. `.decimalPad` / `.numberPad` have no
//  return key, so trade and search inputs need an explicit Done toolbar plus a
//  tap-to-dismiss affordance.
//

import SwiftUI
import UIKit

extension View {
    /// Adds a "完成" (Done) toolbar above the keyboard so users on decimal/number
    /// pads — which have no return key — can dismiss it.
    func dismissableKeyboardToolbar() -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") {
                    hideKeyboard()
                }
            }
        }
    }

    /// Ends any active text editing (collapses the keyboard).
    func hideKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil, from: nil, for: nil
        )
    }
}
