//
//  Components.swift
//  可乐美化包 Pro — 复用小组件
//
//  by可乐
//

import SwiftUI
import UIKit

struct ShareSheet: UIViewControllerRepresentable {
    let url: URL?

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let items: [Any]
        if let url = url {
            items = [url]
        } else {
            items = ["可乐美化包 Pro · by可乐"]
        }
        return UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct StatBox: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(Theme.mono(18, .semibold))
                .foregroundColor(Theme.gold)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(Theme.cn(10))
                .kerning(0.8)
                .foregroundColor(Theme.sub)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(Theme.bgRaise)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .stroke(Theme.hair.opacity(0.6), lineWidth: 0.6)
        )
    }
}

struct InfoRow: View {
    let key: String
    let value: String

    var body: some View {
        HStack(alignment: .top) {
            Text(key)
                .font(Theme.cn(12))
                .foregroundColor(Theme.sub)
                .frame(width: 78, alignment: .leading)
            Text(value)
                .font(Theme.mono(12))
                .foregroundColor(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
    }
}

struct SectionHeader: View {
    let title: String
    var trailing: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            Rectangle()
                .fill(Theme.gold)
                .frame(width: 3, height: 11)
            Text(title)
                .font(Theme.cn(12, .semibold))
                .kerning(1.4)
                .foregroundColor(Theme.text)
            Spacer()
            if let trailing = trailing {
                Text(trailing)
                    .font(Theme.mono(10))
                    .foregroundColor(Theme.sub)
            }
        }
    }
}

struct KindTag: View {
    let kind: PakKind

    private var color: Color {
        switch kind {
        case .pak: return Theme.gold
        case .sig: return Theme.ok
        case .ucas: return Color(red: 0.45, green: 0.68, blue: 0.92)
        case .utoc: return Color(red: 0.72, green: 0.56, blue: 0.92)
        case .other: return Theme.sub
        }
    }

    var body: some View {
        Text(kind.rawValue)
            .font(Theme.mono(9, .semibold))
            .foregroundColor(color)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .overlay(
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .stroke(color.opacity(0.6), lineWidth: 0.7)
            )
    }
}
