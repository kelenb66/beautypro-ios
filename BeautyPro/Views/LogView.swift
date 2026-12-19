//
//  LogView.swift
//  可乐美化包 Pro — 日志页
//
//  by可乐
//

import SwiftUI

struct LogView: View {
    @EnvironmentObject var state: AppState
    @ObservedObject var log: LogStore
    @Environment(\.presentationMode) private var presentationMode
    @State private var showShare = false

    init(log: LogStore) {
        self.log = log
    }

    private func color(for level: LogLevel) -> Color {
        switch level {
        case .info: return Theme.sub
        case .ok: return Theme.ok
        case .warn: return Theme.gold
        case .err: return Theme.danger
        }
    }

    var body: some View {
        NavigationView {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 0) {
                    ScrollView(showsIndicators: true) {
                        LazyVStack(alignment: .leading, spacing: 6) {
                            if log.lines.isEmpty {
                                Text("暂无日志")
                                    .font(Theme.mono(11))
                                    .foregroundColor(Theme.sub)
                                    .padding(.top, 20)
                            }
                            ForEach(log.lines) { line in
                                HStack(alignment: .top, spacing: 6) {
                                    Text(line.stamp)
                                        .font(Theme.mono(9))
                                        .foregroundColor(Theme.hair)
                                    Text(line.level.tag)
                                        .font(Theme.mono(9, .semibold))
                                        .foregroundColor(color(for: line.level))
                                        .frame(width: 34, alignment: .leading)
                                    Text(line.text)
                                        .font(Theme.mono(10))
                                        .foregroundColor(Theme.text)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                    }
                    HairLine()
                    HStack(spacing: 10) {
                        Button {
                            log.clear()
                            Haptics.tap()
                        } label: {
                            Text("清空")
                                .font(Theme.cn(12))
                                .foregroundColor(Theme.text)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(RoundedRectangle(cornerRadius: 6).fill(Theme.panel))
                        }
                        Button {
                            showShare = true
                        } label: {
                            Text("导出日志")
                                .font(Theme.cn(12))
                                .foregroundColor(Theme.bg)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(RoundedRectangle(cornerRadius: 6).fill(Theme.gold))
                        }
                    }
                    .padding(14)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("运行日志 · by可乐")
                        .font(Theme.cn(13, .semibold))
                        .foregroundColor(Theme.text)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        presentationMode.wrappedValue.dismiss()
                    } label: {
                        Text("关闭")
                            .font(Theme.cn(13))
                            .foregroundColor(Theme.gold)
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showShare) {
            ShareSheet(url: log.logFileURL)
        }
    }
}
