//
//  ImportSourceView.swift
//  可乐美化包 Pro — Inbox 通道（绕过系统文件选择器）
//
//  by可乐
//
//  为什么要有这一页：系统文件选择器只把「已下载到本地」且类型匹配的文件点亮，
//  iCloud 里没下载的文件、以及部分网盘导出的奇怪后缀会是灰的，点不动。
//  直接扫 App 自己的「文件」目录就没有这个限制。
//

import SwiftUI

struct ImportSourceView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.presentationMode) private var presentationMode

    var body: some View {
        NavigationView {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 0) {
                    instructionCard

                    if !state.inboxItems.isEmpty {
                        Button {
                            Haptics.tap()
                            state.importAllInbox()
                        } label: {
                            Text("全部导入（\(state.inboxItems.filter { $0.supported }.count) 项）")
                                .font(Theme.cn(12, .medium))
                                .foregroundColor(Theme.bg)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(Theme.gold)
                                )
                        }
                        .disabled(state.busy)
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                    }

                    if state.inboxItems.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "tray")
                                .font(.system(size: 26))
                                .foregroundColor(Theme.hair)
                            Text("这个目录里还没有压缩包")
                                .font(Theme.cn(13))
                                .foregroundColor(Theme.sub)
                            Text("把 zip / pak 拷进上面的路径后点右上角刷新")
                                .font(Theme.cn(11))
                                .foregroundColor(Theme.hair)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 30)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ScrollView(showsIndicators: false) {
                            VStack(spacing: 8) {
                                ForEach(state.inboxItems) { item in
                                    row(item)
                                }
                            }
                            .padding(16)
                        }
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Inbox 通道 · by可乐")
                        .font(Theme.cn(13, .semibold))
                        .foregroundColor(Theme.text)
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        state.refreshInbox()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.gold)
                    }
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
        .onAppear { state.refreshInbox() }
    }

    private var instructionCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("把 pak / zip 放到这里")
                .font(Theme.cn(12, .semibold))
                .foregroundColor(Theme.text)
            Text("文件 App → 我的 iPhone → 可乐美化包 → BeautyPro → Inbox")
                .font(Theme.mono(9))
                .foregroundColor(Theme.gold)
                .fixedSize(horizontal: false, vertical: true)
            Text("也可以用爱思 / Filza 直接把 pak 推进上面这个目录，然后点左上角刷新。")
                .font(Theme.cn(10))
                .foregroundColor(Theme.sub)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Theme.panel)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Theme.gold.opacity(0.28), lineWidth: 0.7)
        )
        .padding(.horizontal, 16)
        .padding(.top, 12)
    }

    private func row(_ item: InboxCandidate) -> some View {
        Button {
            Haptics.tap()
            state.importInbox(item)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: item.supported ? "archivebox" : "doc")
                    .font(.system(size: 15))
                    .foregroundColor(item.supported ? Theme.gold : Theme.hair)
                    .frame(width: 20)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                        .font(Theme.cn(12))
                        .foregroundColor(item.supported ? Theme.text : Theme.sub)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text("\(item.kindLabel) · \(FileOps.humanSize(item.size))")
                        .font(Theme.mono(9))
                        .foregroundColor(item.supported ? Theme.sub : Theme.hair)
                }
                Spacer(minLength: 6)
                Text(item.supported ? "导入" : "不支持")
                    .font(Theme.cn(11, .medium))
                    .foregroundColor(item.supported ? Theme.gold : Theme.hair)
            }
            .padding(11)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Theme.bgRaise)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(Theme.hair.opacity(0.5), lineWidth: 0.6)
            )
        }
        .disabled(!item.supported || state.busy)
    }
}
