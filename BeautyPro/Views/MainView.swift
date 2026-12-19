//
//  MainView.swift
//  可乐美化包 Pro — 主界面
//
//  by可乐
//

import SwiftUI

struct MainView: View {
    @EnvironmentObject var state: AppState

    @State private var showLog = false
    @State private var showAbout = false
    @State private var showBackups = false

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        ZStack(alignment: .top) {
            Theme.bg.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    statusCard
                    statsRow
                    actions
                    if state.mode == .bridge {
                        appPicker
                    }
                    pakList
                    footer
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, state.panelVisible ? 120 : 40)
            }
        }
        .sheet(isPresented: $showLog) {
            LogView(log: state.log).environmentObject(state)
        }
        .sheet(isPresented: $showAbout) {
            AboutView().environmentObject(state)
        }
        .sheet(isPresented: $showBackups) {
            BackupsView().environmentObject(state)
        }
        .sheet(isPresented: $state.showInbox) {
            ImportSourceView().environmentObject(state)
        }
    }

    // MARK: - 头部

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("可乐美化包")
                        .font(Theme.cn(24, .bold))
                        .kerning(1.5)
                        .foregroundColor(Theme.text)
                    Text("PRO / PAK BRIDGE")
                        .font(Theme.mono(9, .medium))
                        .kerning(2)
                        .foregroundColor(Theme.goldDim)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    GoldBadge(text: state.mode.rawValue, active: state.mode == .bridge)
                    Text("by可乐")
                        .font(Theme.mono(9, .medium))
                        .kerning(1.2)
                        .foregroundColor(Theme.sub)
                }
            }
            HairLine()
        }
    }

    // MARK: - 状态卡

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle()
                    .fill(state.busy ? Theme.gold : (state.mode == .bridge ? Theme.ok : Theme.goldDim))
                    .frame(width: 6, height: 6)
                Text(state.title)
                    .font(Theme.cn(14, .semibold))
                    .foregroundColor(Theme.text)
                Spacer()
                if state.busy {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: Theme.gold))
                        .scaleEffect(0.7)
                }
            }
            Text(state.detail)
                .font(Theme.cn(12))
                .foregroundColor(Theme.sub)
                .fixedSize(horizontal: false, vertical: true)

            if state.busy || state.progress > 0 {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.hair.opacity(0.55))
                        Capsule()
                            .fill(Theme.gold)
                            .frame(width: max(2, geo.size.width * CGFloat(min(max(state.progress, 0), 1))))
                    }
                }
                .frame(height: 2)
                if !state.progressText.isEmpty {
                    Text(state.progressText)
                        .font(Theme.mono(9))
                        .foregroundColor(Theme.goldDim)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            HairLine()
            HStack(spacing: 6) {
                Text("来源")
                    .font(Theme.cn(10))
                    .foregroundColor(Theme.sub)
                Text(state.lastImportName)
                    .font(Theme.mono(10))
                    .foregroundColor(Theme.text)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Theme.panel)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Theme.hair.opacity(0.7), lineWidth: 0.7)
        )
    }

    // MARK: - 统计

    private var statsRow: some View {
        HStack(spacing: 10) {
            StatBox(value: "\(state.paks.filter { $0.kind == .pak }.count)", label: "PAK")
            StatBox(value: FileOps.humanSize(state.paks.reduce(Int64(0)) { $0 + $1.size }), label: "体积")
            StatBox(value: "\(state.backups.count)", label: "备份集")
        }
    }

    // MARK: - 操作

    private var actions: some View {
        VStack(spacing: 10) {
            Button {
                Haptics.tap()
                state.showImporter = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.up")
                    Text("上传 pak（可多选）")
                }
            }
            .buttonStyle(GoldButtonStyle(filled: true))
            .disabled(state.busy)

            Text("一次可以选多个 pak，pak + sig 一起选也行；选 zip 或文件夹同样能处理。")
                .font(Theme.cn(10))
                .foregroundColor(Theme.sub)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 2)

            Button {
                Haptics.tap()
                state.refreshInbox()
                state.showInbox = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "tray.and.arrow.down")
                        .font(.system(size: 12))
                    Text("选不中文件？用 Inbox 通道上传")
                        .font(Theme.cn(12))
                }
                .foregroundColor(Theme.gold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(Theme.gold.opacity(0.45), lineWidth: 0.7)
                )
            }
            .disabled(state.busy)

            LazyVGrid(columns: columns, spacing: 10) {
                actionButton("重新扫描", "arrow.triangle.2.circlepath") {
                    state.rescanCurrent()
                }
                actionButton("备份当前", "externaldrive.badge.timemachine") {
                    state.makeBackup()
                }
                actionButton("还原备份", "arrow.uturn.backward") {
                    state.refreshBackups()
                    showBackups = true
                }
                actionButton("导出到文件", "folder.badge.plus") {
                    state.exportPackage()
                }
            }

            Button {
                state.shareManifest()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "doc.text")
                    Text("分享 manifest.json")
                }
            }
            .buttonStyle(GoldButtonStyle())
        }
    }

    private func actionButton(_ title: String, _ icon: String, _ action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .regular))
                    .foregroundColor(Theme.gold)
                Text(title)
                    .font(Theme.cn(12))
                    .foregroundColor(Theme.text)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Theme.panel)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(Theme.hair.opacity(0.7), lineWidth: 0.7)
            )
        }
        .disabled(state.busy)
        .opacity(state.busy ? 0.5 : 1)
    }

    // MARK: - 容器选择（仅 Bridge 模式）

    private var appPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "目标容器", trailing: "\(state.apps.count) 个")
            if state.apps.isEmpty {
                Text("未枚举到第三方容器")
                    .font(Theme.cn(12))
                    .foregroundColor(Theme.sub)
            } else {
                Menu {
                    ForEach(state.apps) { app in
                        Button {
                            state.selectedBundleID = app.bundleID
                        } label: {
                            Text(app.shortName)
                        }
                    }
                } label: {
                    HStack {
                        Text(state.selectedApp?.shortName ?? "选择应用")
                            .font(Theme.cn(13))
                            .foregroundColor(Theme.text)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.goldDim)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Theme.panel)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(Theme.hair.opacity(0.7), lineWidth: 0.7)
                    )
                }
                if let app = state.selectedApp {
                    Text(app.dataURL?.path ?? "数据容器未定位")
                        .font(Theme.mono(9))
                        .foregroundColor(Theme.sub)
                        .lineLimit(2)
                        .truncationMode(.middle)
                }
            }
        }
    }

    // MARK: - 资源列表

    private var pakList: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "资源清单", trailing: state.scanRootLabel)
            if state.paks.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "shippingbox")
                        .font(.system(size: 22))
                        .foregroundColor(Theme.hair)
                    Text("还没有资源，点上面「上传 pak」")
                        .font(Theme.cn(12))
                        .foregroundColor(Theme.sub)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 26)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Theme.bgRaise)
                )
            } else {
                pakTable
            }
        }
    }

    private var pakTable: some View {
        let top = Array(state.paks.prefix(30))
        let lastID = top.last?.id
        return VStack(spacing: 0) {
            ForEach(top) { item in
                HStack(spacing: 10) {
                    KindTag(kind: item.kind)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name)
                            .font(Theme.cn(12))
                            .foregroundColor(Theme.text)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text(item.sha256 == "—" ? item.relativePath : String(item.sha256.prefix(16)) + "…")
                            .font(Theme.mono(9))
                            .foregroundColor(Theme.sub)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    Text(FileOps.humanSize(item.size))
                        .font(Theme.mono(10))
                        .foregroundColor(Theme.goldDim)
                }
                .padding(.vertical, 9)
                if item.id != lastID { HairLine() }
            }
            if state.paks.count > 30 {
                HairLine()
                Text("还有 \(state.paks.count - 30) 个文件，详见 manifest.json")
                    .font(Theme.mono(10))
                    .foregroundColor(Theme.sub)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 10)
            }
        }
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Theme.bgRaise)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(Theme.hair.opacity(0.5), lineWidth: 0.6)
        )
    }

    // MARK: - 底部

    private var footer: some View {
        HStack(spacing: 10) {
            Button {
                showLog = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "text.alignleft")
                    Text("日志")
                }
                .font(Theme.cn(12))
                .foregroundColor(Theme.text)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(RoundedRectangle(cornerRadius: 6).fill(Theme.panel))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.hair.opacity(0.7), lineWidth: 0.7))
            }
            Button {
                showAbout = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "info.circle")
                    Text("关于")
                }
                .font(Theme.cn(12))
                .foregroundColor(Theme.text)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(RoundedRectangle(cornerRadius: 6).fill(Theme.panel))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.hair.opacity(0.7), lineWidth: 0.7))
            }
        }
    }
}
