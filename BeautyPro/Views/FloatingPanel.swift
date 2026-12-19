//
//  FloatingPanel.swift
//  可乐美化包 Pro — 应用内悬浮面板（可拖动）
//
//  by可乐
//

import SwiftUI

struct FloatingPanel: View {
    @EnvironmentObject var state: AppState

    @State private var offset: CGSize = .zero
    @State private var dragStart: CGSize = .zero
    @State private var showLog = false
    @State private var showAbout = false
    @State private var collapsed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle()
                    .fill(state.mode == .bridge ? Theme.ok : Theme.goldDim)
                    .frame(width: 5, height: 5)
                Text("可乐美化包 · 悬浮")
                    .font(Theme.cn(11, .semibold))
                    .foregroundColor(Theme.text)
                Spacer()
                Image(systemName: collapsed ? "chevron.up" : "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(Theme.goldDim)
            }

            if !collapsed {
                HStack(spacing: 6) {
                    GoldBadge(text: state.mode.rawValue, active: state.mode == .bridge)
                    Text(state.title)
                        .font(Theme.mono(9))
                        .foregroundColor(Theme.sub)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }

                Text(state.detail)
                    .font(Theme.cn(10))
                    .foregroundColor(Theme.sub)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                HairLine()

                HStack(spacing: 6) {
                    miniButton("日志") { showLog = true }
                    miniButton("关于") { showAbout = true }
                    miniButton("隐藏") {
                        withAnimation(.easeInOut(duration: 0.25)) { state.panelVisible = false }
                    }
                }
            }
        }
        .padding(11)
        .frame(width: 218, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Theme.panel)
                .shadow(color: Color.black.opacity(0.5), radius: 12, x: 0, y: 6)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(Theme.hair.opacity(0.85), lineWidth: 0.8)
        )
        .offset(x: offset.width, y: offset.height)
        .gesture(
            DragGesture()
                .onChanged { value in
                    offset = CGSize(
                        width: dragStart.width + value.translation.width,
                        height: dragStart.height + value.translation.height
                    )
                }
                .onEnded { _ in
                    dragStart = offset
                }
        )
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.22)) { collapsed.toggle() }
        }
        .sheet(isPresented: $showLog) {
            LogView(log: state.log).environmentObject(state)
        }
        .sheet(isPresented: $showAbout) {
            AboutView().environmentObject(state)
        }
    }

    private func miniButton(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Text(title)
                .font(Theme.cn(10))
                .foregroundColor(Theme.text)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Theme.bgRaise)
                )
        }
    }
}
