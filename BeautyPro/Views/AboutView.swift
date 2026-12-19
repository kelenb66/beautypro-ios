//
//  AboutView.swift
//  可乐美化包 Pro — 关于页
//
//  by可乐
//

import SwiftUI

struct AboutView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.presentationMode) private var presentationMode

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }
    private var build: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }

    var body: some View {
        NavigationView {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("可乐美化包 PRO")
                                .font(Theme.cn(22, .bold))
                                .kerning(1.4)
                                .foregroundColor(Theme.text)
                            Text("PAK BRIDGE TOOLKIT")
                                .font(Theme.mono(9, .medium))
                                .kerning(2)
                                .foregroundColor(Theme.goldDim)
                            GoldBadge(text: "by可乐", active: true)
                                .padding(.top, 4)
                        }

                        HairLine()

                        VStack(alignment: .leading, spacing: 0) {
                            InfoRow(key: "版本", value: "\(version) (\(build))")
                            HairLine()
                            InfoRow(key: "Bundle ID", value: "com.cola.beautypro")
                            HairLine()
                            InfoRow(key: "最低系统", value: "iOS 15.0+")
                            HairLine()
                            InfoRow(key: "当前模式", value: "\(state.mode.rawValue) · \(state.mode.title)")
                            HairLine()
                            InfoRow(key: "工作区", value: "Documents/BeautyPro")
                            HairLine()
                            InfoRow(key: "作者", value: "by可乐")
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            SectionHeader(title: "功能边界")
                            aboutParagraph("Bridge 模式：可直接枚举应用容器、读写 Paks 目录，完成扫描 / 备份 / 覆盖 / 还原。")
                            aboutParagraph("Fallback 模式：只做解压、识别、备份与导出，生成 manifest.json，由重签工具或文件管理器手动替换。")
                            aboutParagraph("本工具不包含任何内核利用或提权代码，拿不到权限时一律明确失败，不做假成功提示。")
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            SectionHeader(title: "使用提醒")
                            aboutParagraph("替换资源前务必先备份；不同游戏版本对 pak 校验严格，签名文件（.sig）与 pak 必须成对处理。")
                            aboutParagraph("修改他人游戏资源可能违反该游戏用户协议，请在你自己拥有或获得授权的环境内使用。")
                        }

                        Text("Made by 可乐 · 2026")
                            .font(Theme.mono(9))
                            .kerning(1.4)
                            .foregroundColor(Theme.hair)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 6)
                    }
                    .padding(18)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("关于")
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
    }

    private func aboutParagraph(_ text: String) -> some View {
        Text(text)
            .font(Theme.cn(12))
            .foregroundColor(Theme.sub)
            .lineSpacing(4)
            .fixedSize(horizontal: false, vertical: true)
    }
}
