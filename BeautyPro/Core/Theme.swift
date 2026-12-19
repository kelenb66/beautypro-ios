//
//  Theme.swift
//  可乐美化包 Pro
//
//  by可乐
//

import SwiftUI
import UIKit

enum Theme {
    static let bg = Color(red: 0.043, green: 0.043, blue: 0.051)
    static let bgRaise = Color(red: 0.067, green: 0.067, blue: 0.078)
    static let panel = Color(red: 0.090, green: 0.090, blue: 0.102)
    static let hair = Color(red: 0.22, green: 0.20, blue: 0.14)
    static let gold = Color(red: 0.855, green: 0.714, blue: 0.384)
    static let goldDim = Color(red: 0.576, green: 0.482, blue: 0.267)
    static let text = Color(red: 0.925, green: 0.914, blue: 0.886)
    static let sub = Color(red: 0.545, green: 0.545, blue: 0.514)
    static let danger = Color(red: 0.858, green: 0.302, blue: 0.278)
    static let ok = Color(red: 0.400, green: 0.780, blue: 0.522)

    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    static func cn(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
}

enum Haptics {
    static func tap() {
        #if os(iOS)
        let g = UIImpactFeedbackGenerator(style: .light)
        g.impactOccurred()
        #endif
    }
    static func ok() {
        #if os(iOS)
        let g = UINotificationFeedbackGenerator()
        g.notificationOccurred(.success)
        #endif
    }
    static func fail() {
        #if os(iOS)
        let g = UINotificationFeedbackGenerator()
        g.notificationOccurred(.error)
        #endif
    }
}

struct HairLine: View {
    var body: some View {
        Rectangle()
            .fill(Theme.hair.opacity(0.7))
            .frame(height: 0.5)
    }
}

struct GoldBadge: View {
    let text: String
    var active: Bool = true

    var body: some View {
        Text(text)
            .font(Theme.mono(10, .semibold))
            .kerning(1.2)
            .foregroundColor(active ? Theme.bg : Theme.goldDim)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(active ? Theme.gold : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .stroke(Theme.gold.opacity(active ? 0 : 0.55), lineWidth: 0.8)
            )
    }
}

struct GoldButtonStyle: ButtonStyle {
    var filled: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.cn(15, .medium))
            .foregroundColor(filled ? Theme.bg : Theme.text)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(filled ? Theme.gold : Theme.panel)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(filled ? Color.clear : Theme.hair, lineWidth: 0.8)
            )
            .opacity(configuration.isPressed ? 0.72 : 1.0)
    }
}
