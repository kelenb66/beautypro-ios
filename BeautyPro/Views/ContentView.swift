//
//  ContentView.swift
//  可乐美化包 Pro — 根视图
//
//  by可乐
//

import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject var state: AppState

    /// public.item 是所有文件/文件夹的根类型，用它不会把第三方格式（7z、rar、
    /// 网盘导出的奇怪后缀）灰掉；具体能不能处理交给解压那一层判断。
    private var importTypes: [UTType] {
        [.item]
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Theme.bg.ignoresSafeArea()

            Group {
                if state.phase == .intro {
                    IntroView()
                        .transition(.opacity)
                } else {
                    MainView()
                        .transition(.opacity)
                }
            }

            if state.phase == .main && state.panelVisible {
                FloatingPanel()
                    .padding(.trailing, 14)
                    .padding(.bottom, 16)
                    .transition(.scale(scale: 0.95).combined(with: .opacity))
            }

            if let toast = state.toast {
                VStack {
                    Text(toast)
                        .font(Theme.cn(12, .medium))
                        .foregroundColor(Theme.bg)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(
                            Capsule().fill(Theme.gold)
                        )
                        .padding(.top, 10)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .allowsHitTesting(false)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .preferredColorScheme(.dark)
        .fileImporter(
            isPresented: $state.showImporter,
            allowedContentTypes: importTypes,
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                state.handleImportSelection(urls)
            case .failure(let error):
                state.showToast("选择文件失败：\(error.localizedDescription)")
            }
        }
        .sheet(isPresented: $state.showShare) {
            ShareSheet(url: state.shareURL)
        }
    }
}
