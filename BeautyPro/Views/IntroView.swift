//
//  IntroView.swift
//  可乐美化包 Pro — 启动页
//
//  by可乐
//

import SwiftUI

struct IntroView: View {
    @EnvironmentObject var state: AppState

    @State private var ringTrim: CGFloat = 0
    @State private var titleOpacity: Double = 0
    @State private var subOpacity: Double = 0
    @State private var scanLine: CGFloat = 0

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            // 背景细网格
            GeometryReader { geo in
                Path { p in
                    let step: CGFloat = 28
                    var x: CGFloat = 0
                    while x < geo.size.width {
                        p.move(to: CGPoint(x: x, y: 0))
                        p.addLine(to: CGPoint(x: x, y: geo.size.height))
                        x += step
                    }
                    var y: CGFloat = 0
                    while y < geo.size.height {
                        p.move(to: CGPoint(x: 0, y: y))
                        p.addLine(to: CGPoint(x: geo.size.width, y: y))
                        y += step
                    }
                }
                .stroke(Theme.gold.opacity(0.045), lineWidth: 0.5)
            }
            .ignoresSafeArea()

            VStack(spacing: 22) {
                ZStack {
                    Circle()
                        .stroke(Theme.hair.opacity(0.5), lineWidth: 0.8)
                        .frame(width: 132, height: 132)
                    Circle()
                        .trim(from: 0, to: ringTrim)
                        .stroke(Theme.gold, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                        .frame(width: 132, height: 132)
                        .rotationEffect(.degrees(-90))
                    Circle()
                        .fill(Theme.gold.opacity(0.09))
                        .frame(width: 88, height: 88)
                    VStack(spacing: 2) {
                        Text("可乐")
                            .font(Theme.cn(22, .bold))
                            .foregroundColor(Theme.gold)
                        Text("BEAUTY")
                            .font(Theme.mono(8, .semibold))
                            .kerning(2.4)
                            .foregroundColor(Theme.goldDim)
                    }
                }
                .padding(.bottom, 4)

                VStack(spacing: 8) {
                    Text("可乐美化包 PRO")
                        .font(Theme.cn(26, .bold))
                        .kerning(2)
                        .foregroundColor(Theme.text)
                    Text("PAK BRIDGE · EXTRACT · BACKUP · RESTORE")
                        .font(Theme.mono(9, .medium))
                        .kerning(1.6)
                        .foregroundColor(Theme.goldDim)
                }
                .opacity(titleOpacity)

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Theme.hair.opacity(0.5))
                        .frame(width: 168, height: 2)
                    Capsule()
                        .fill(Theme.gold)
                        .frame(width: 60, height: 2)
                        .offset(x: scanLine)
                }
                .clipped()
                .opacity(subOpacity)

                Text("by可乐")
                    .font(Theme.mono(11, .medium))
                    .kerning(1.8)
                    .foregroundColor(Theme.goldDim)
                    .opacity(subOpacity)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.1)) { ringTrim = 1.0 }
            withAnimation(.easeOut(duration: 0.9).delay(0.15)) { titleOpacity = 1.0 }
            withAnimation(.easeOut(duration: 0.9).delay(0.35)) { subOpacity = 1.0 }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                scanLine = 108
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                state.boot()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                withAnimation(.easeInOut(duration: 0.35)) {
                    state.phase = .main
                }
            }
        }
    }
}
