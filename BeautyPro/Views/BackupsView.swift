//
//  BackupsView.swift
//  可乐美化包 Pro — 备份集列表
//
//  by可乐
//

import SwiftUI

struct BackupsView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.presentationMode) private var presentationMode

    var body: some View {
        NavigationView {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 0) {
                    if state.backups.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "externaldrive")
                                .font(.system(size: 26))
                                .foregroundColor(Theme.hair)
                            Text("还没有备份集")
                                .font(Theme.cn(13))
                                .foregroundColor(Theme.sub)
                            Text("先导入资源并点「备份当前」")
                                .font(Theme.cn(11))
                                .foregroundColor(Theme.hair)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ScrollView(showsIndicators: false) {
                            VStack(spacing: 10) {
                                ForEach(state.backups) { record in
                                    backupRow(record)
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
                    Text("备份集 · by可乐")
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
        .onAppear { state.refreshBackups() }
    }

    private func backupRow(_ record: BackupRecord) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(record.id)
                    .font(Theme.mono(11, .semibold))
                    .foregroundColor(Theme.text)
                Spacer()
                Text(record.title)
                    .font(Theme.mono(10))
                    .foregroundColor(Theme.goldDim)
            }
            Text("\(record.fileCount) 个文件 · \(FileOps.humanSize(record.totalSize)) · \(record.sourceLabel)")
                .font(Theme.cn(11))
                .foregroundColor(Theme.sub)
                .lineLimit(2)
            HStack(spacing: 10) {
                Button {
                    state.restore(record)
                    presentationMode.wrappedValue.dismiss()
                } label: {
                    Text(state.mode == .bridge ? "还原" : "还原（需桥接）")
                        .font(Theme.cn(12, .medium))
                        .foregroundColor(state.mode == .bridge ? Theme.bg : Theme.sub)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 5)
                                .fill(state.mode == .bridge ? Theme.gold : Theme.bgRaise)
                        )
                }
                Button {
                    state.deleteBackup(record)
                } label: {
                    Text("删除")
                        .font(Theme.cn(12))
                        .foregroundColor(Theme.danger)
                        .frame(width: 76)
                        .padding(.vertical, 9)
                        .background(RoundedRectangle(cornerRadius: 5).fill(Theme.bgRaise))
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Theme.panel)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Theme.hair.opacity(0.65), lineWidth: 0.7)
        )
    }
}
